-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local blocks = require("blocks")
local funcs = require("funcs")
local registry = require("registry")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")

local WAIT = "kickside.work.blocks:wait_for_item"

local function define()
    test.describe("Work Blocks", function()
        local execution = assert(assert(blocks.plan({ block_id = WAIT, config = {} })).config.func_id)
        test.it("registers the Work execution principal for board reads and publication", function()
            local owner = scoped.admin()
            local h = scoped.board(owner)
            local grants = assert(owner.call("contract_request", {
                contract = "kickside.component:component_service", method = "list_access",
                value = { component_id = h.id },
            }))
            test.is_true(grants.success)
            local mask
            for _, grant in ipairs(grants.access) do
                if grant.subject_type == "service" and grant.subject_id == "kickside.work.execution" then
                    mask = grant.access_mask
                end
            end
            test.eq(mask, 1 | 2 | 8)
        end)

        test.it("offers public tools as virtual Blocks", function()
            local catalog = assert(blocks.catalog())
            for _, name in ipairs({"find_items","get_item","apply","transition","comment","report",
                "bulk","bulk_status","cancel_bulk","plan_move","move","move_status"}) do
                local id = "kickside.work.traits:" .. name
                local current = catalog[id]
                test.not_nil(current); test.eq(current.source_kind, "tool"); test.is_true(current.public)
                local plan, err = blocks.plan({block_id=id,config={}})
                test.is_nil(err,tostring(err)); test.not_nil(plan)
            end
            local report, err = blocks.plan({ block_id = "kickside.work.traits:report", config = { kind = "progress" } })
            assert(report, tostring(err))
            test.eq(report.config.func_id, "kickside.work.traits:report")
            test.contains(report.config.input_transform.default, "progress")
        end)
        test.it("lowers an item wait with its deadline as Block configuration", function()
            local catalog = assert(blocks.catalog())
            test.not_nil(catalog[WAIT])
            local plan, err = blocks.plan({ block_id = WAIT, config = { timeout_ms = 2000 } })
            assert(plan, tostring(err))
            test.eq(assert(registry.get(assert(plan.config.func_id))).kind, "function.lua")
            test.eq(plan.config.args.config.timeout_ms, 2000)
        end)

        test.it("reads at a committed sequence and waits at the same position with board READ", function()
            local h = scoped.board(scoped.admin(), fixture.workflow(fixture.fresh_prefix()))
            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local item = steps.create(h, "task", { title = "Reader target" })
            local seq = assert(steps.get(h, item)).as_of

            local page = assert(reader.call("query", { min_seq = seq }, h.id))
            test.is_true(page.as_of >= seq)
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, item)
            local point = assert(reader.call("get", { item = { id = item }, min_seq = seq }, h.id))
            test.is_true(point.as_of >= seq)
            test.eq(point.item.id, item)

            local client = funcs.new():with_actor(reader.actor):with_scope(reader.scope)
            local waited, wait_err = client:call(execution, {
                input = { board_id = h.id, item = item, state = "canceled", cursor = { seq = seq, item_id = "" } },
                config = { timeout_ms = 100 },
            })
            assert(waited, steps.detail(wait_err))
            test.eq(waited.status, "timed_out")
            test.is_nil(waited.item)
            test.is_true(waited.cursor.seq >= seq)

            local cursor, core_err = reader.call("contract_request", {
                contract = "kickside.core:threads", method = "get_projection_cursor",
                value = { thread_id = h.id, kind = "kickside.work:board_model" },
            })
            test.is_nil(cursor)
            test.eq(assert(core_err):kind(), errors.PERMISSION_DENIED, steps.detail(core_err))
            test.eq(core_err:details().code, "thread_event_read_denied", steps.detail(core_err))
        end)

        test.it("checks current state and wakes on a target change under the caller's READ access", function()
            local h = scoped.board(scoped.admin(), fixture.workflow(fixture.fresh_prefix()))
            local item = steps.create(h, "task", { title = "Target" })
            local other = steps.create(h, "task", { title = "Other" })
            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local client = funcs.new():with_actor(reader.actor):with_scope(reader.scope)
            local input = { board_id = h.id, item = item, state = "todo" }
            local first, err = client:call(execution, { input = input, config = { timeout_ms = 5000 } })
            assert(first, steps.detail(err)); test.eq(first.status, "matched")
            test.eq(first.item.id, item); test.eq(first.item.state, "todo")
            local point = assert(reader.call("get", { item = { id = item } }, h.id))
            test.eq(point.item.id, first.item.id)
            test.eq(point.item.version, first.item.version)

            input.state, input.cursor = "canceled", first.cursor
            local pending = assert(client:async(execution, { input = input, config = { timeout_ms = 5000 } }))
            test.eq(steps.one(h, { op = "transition", item = other, transition = "cancel" }).status, "applied")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "cancel" }).status, "applied")
            assert(pending:response():receive())
            local result, wait_err = pending:result()
            assert(result, steps.detail(wait_err))
            local matched = result:data()
            test.eq(matched.status, "matched"); test.eq(matched.item.id, item)
            test.eq(matched.item.state, "canceled")
            test.is_true(matched.cursor.seq > first.cursor.seq)

            input.state, input.cursor = "doing", matched.cursor
            local access_stamp = input.cursor.access
            input.cursor.access = "outdated-access"
            local timed = assert(client:call(execution, { input = input, config = { timeout_ms = 100 } }))
            test.eq(timed.status, "timed_out"); test.is_nil(timed.item)
            test.eq(timed.cursor.access, access_stamp)
            local outsider = scoped.member()
            local denied, denial = funcs.new():with_actor(outsider.actor):with_scope(outsider.scope):call(
                execution, { input = input, config = { timeout_ms = 100 } })
            test.is_nil(denied); test.not_nil(denial)
        end)

        test.it("requires item visibility even with board READ", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[#declaration.fields + 1] = { code = "level", form = "text", index = "key" }
            local task = declaration.item_types[3]
            task.fields[#task.fields + 1] = "level"
            declaration.visibility = { field = "level", levels = { { id = "hidden", holders = {} } } }
            local h = scoped.board(scoped.admin(), declaration)
            local item = steps.create(h, "task")
            test.eq(steps.one(h, { op = "set", item = item, values = { level = "hidden" } }).status, "applied")
            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local result, err = funcs.new():with_actor(reader.actor):with_scope(reader.scope):call(
                execution, { input = { board_id = h.id, item = item, state = "open" } })
            test.is_nil(result)
            test.eq(err:kind(), errors.NOT_FOUND)
            test.eq(err:details().code, "item_not_found")
        end)

        test.it("returns a head cursor while an idle target shares a busy board", function()
            local reader = scoped.admin()
            local h = scoped.board(reader, fixture.workflow(fixture.fresh_prefix()))
            local item = steps.create(h, "task", { title = "Idle" })
            local client = funcs.new():with_actor(reader.actor):with_scope(reader.scope)
            local input = { board_id = h.id, item = item, state = "todo" }
            local first = assert(client:call(execution, { input = input }))

            local ops = {}
            for i = 1, 30 do ops[i] = { op = "create", type = "task", values = { title = "Unrelated " .. i } } end
            local applied = assert(h.call("apply", { ops = ops }))
            test.eq(applied.outcomes[#ops].status, "applied")
            local head = assert(steps.get(h, item)).as_of
            test.is_true(head > first.cursor.seq)

            input.cursor, input.state = first.cursor, "canceled"
            local timed, err = client:call(execution, { input = input, config = { timeout_ms = 200 } })
            assert(timed, steps.detail(err))
            test.eq(timed.status, "timed_out")
            test.eq(timed.cursor.seq, head)
            test.eq(timed.cursor.item_id, "", "a point wait returns the unfiltered feed head")
            test.is_nil(timed.cursor.position)

            local pending = assert(client:async(execution, { input = input, config = { timeout_ms = 5000 } }))
            test.eq(steps.one(h, { op = "transition", item = item, transition = "cancel" }).status, "applied")
            assert(pending:response():receive())
            local result, wait_err = pending:result()
            assert(result, steps.detail(wait_err))
            local matched = result:data()
            test.eq(matched.status, "matched")
            test.eq(matched.item.id, item)
            test.is_true(matched.cursor.seq > head)
            test.eq(matched.cursor.item_id, "")
        end)

        test.it("refuses an item with active parallel regions", function()
            local owner = scoped.admin()
            local h = scoped.board(owner, {
                key_prefix = fixture.fresh_prefix(), fields = {},
                item_types = { { id = "task", process = "flow", fields = {} } },
                processes = { { id = "flow", initial = "todo", states = {
                    { id = "todo", category = "unstarted" },
                    { id = "parallel", category = "started", kind = "parallel", join = "all", regions = {
                        { id = "qa", initial = "review" }, { id = "security", initial = "review" },
                    } },
                    { id = "review", category = "started" }, { id = "done", category = "completed" },
                }, transitions = {
                    { id = "start", from = { "todo" }, to = "parallel" },
                    { id = "pass", from = { "review" }, to = "done" },
                } } },
            })
            local item = steps.create(h, "task")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "start" }).status, "applied")
            local client = funcs.new():with_actor(owner.actor):with_scope(owner.scope)
            local result, err = client:call(execution, {
                input = { board_id = h.id, item = item, state = "review" }, config = { timeout_ms = 200 },
            })
            test.is_nil(result)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "work_wait_parallel_unsupported")
        end)
    end)
end
return { run = test.run_cases(define) }
