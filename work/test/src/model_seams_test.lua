-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local scoped = require("scoped")
local database = require("database")
local registry = require("registry")
local board_fold = require("board_fold")
local item_repo = require("item_repo")
local domain = require("domain")
local storage = require("storage")
local function declaration(): { [string]: unknown }
    local d = fixture.declaration(fixture.fresh_prefix())
    d.plugins = { { use = "app:model_plugin" }, { use = "app:work_plugin" } }
    d.processes[1].states[2] = { id = "done", category = "completed" }
    d.processes[1].transitions = { { id = "finish", from = { "open" }, to = "done", guards = { "app:model_guard" } } }
    return d
end

local function define()
    test.describe("activated model seams", function()
        test.it("classifies added guards and invariants as semantic alongside label edits", function()
            local d = declaration()
            local h = fixture.board({ declaration = d })
            d.processes[1].states[1].name = "Renamed"
            d.processes[1].states[1].invariants = { "app:model_guard" }
            test.eq(assert(h.call("plan_schema", { declaration = d })).class, "semantic")
            d.processes[1].states[1].invariants = nil
            d.processes[1].transitions[1].name = "Renamed transition"
            d.processes[1].transitions[1].guards = { "app:model_group_guard" }
            test.eq(assert(h.call("plan_schema", { declaration = d })).class, "semantic")
        end)
        test.it("honors an exhaustion guard denial without explanatory findings", function()
            local d = declaration()
            d.processes[1].states[3] = { id = "build", category = "started", kind = "automated",
                run = { stage = "build", max_visits = 1, on_exhausted = "stop" } }
            d.processes[1].transitions = {
                { id = "start", from = { "open" }, to = "build" },
                { id = "back", from = { "build" }, to = "open" },
                { id = "stop", from = "any", to = "done", guards = { "app:model_guard" } },
            }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 0 })
            test.eq(steps.one(h, { op = "transition", item = id, transition = "start" }).status, "applied")
            test.eq(steps.one(h, { op = "transition", item = id, transition = "back" }).status, "applied")
            local refused = steps.one(h, { op = "transition", item = id, transition = "start" })
            test.is_true(refused.status ~= "applied")
            test.eq(steps.get(h, id).item.state, "open")
        end)
        test.it("requires every declared plugin dependency before accepting activation", function()
            local h = fixture.board()
            local _, err = h.call("apply_schema", { declaration = { plugins = { { use = "app:model_plugin" } } } })
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_required")
        end)
        test.it("requires both board activation and plugin declaration for a guard", function()
            local h = fixture.board()
            local d = declaration()
            d.plugins = {}
            local _, err = h.call("apply_schema", { declaration = d })
            test.not_nil(err)
            test.eq(err:details().code, "plugin_seam_unowned")
            d.plugins = { { use = "app:model_plugin" }, { use = "app:work_plugin" } }
            d.processes[1].transitions[1].guards = { "app:unlisted_guard" }
            _, err = h.call("apply_schema", { declaration = d })
            test.not_nil(err)
            test.eq(err:details().code, "plugin_seam_unowned")
        end)
        test.it("runs transition guards as the caller for commands point reads and page reads", function()
            local h = fixture.board({ declaration = declaration() })
            local yes = steps.create(h, "task", { estimate = 2 })
            local no = steps.create(h, "task", { estimate = 1 })
            test.eq(#steps.get(h, yes, { "transitions" }).transitions, 1)
            test.eq(#steps.get(h, no, { "transitions" }).transitions, 0)
            local page = assert(h.call("query", { include = { "transitions" } }))
            for _, item in ipairs(page.items) do test.eq(#item.transitions, item.id == yes and 1 or 0) end
            local denied = steps.one(h, { op = "transition", item = no, transition = "finish" })
            test.eq(denied.status, "denied")
            test.eq(denied.findings[1].code, "estimate_required")
            test.eq(steps.one(h, { op = "transition", item = yes, transition = "finish" }).status, "applied")
        end)
        test.it("fails closed on reads and writes when the active plugin or its guard loses admission", function()
            local h = scoped.board(scoped.admin(), declaration())
            local item = steps.create(h, "task", { estimate = 2 })
            local include = { "transitions" }
            for _, id in ipairs({ "app:model_guard_admission", "app:model_plugin_admission" }) do
                test.eq(#assert(h.call("query", { include = include })).items[1].transitions, 1)
                local policy = assert(registry.get(id))
                local changes = assert(registry.snapshot()):changes()
                changes:delete(id)
                assert(changes:apply())
                local page, err = h.call("query", { include = include })
                local applied, apply_err = h.call("apply", { ops = { { op = "transition", item = item, transition = "finish" } } })
                changes = assert(registry.snapshot()):changes()
                changes:create(policy)
                assert(changes:apply())

                test.is_nil(page)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.eq(assert(err):details().code, "guard_unavailable")
                local outcome = assert(applied, steps.detail(apply_err)).outcomes[1]
                test.eq(outcome.status, "unavailable")
                test.eq(outcome.error.details.code, "guard_unavailable")
                test.eq(steps.get(h, item).item.state, "open")
            end
        end)
        test.it("records a passed report when a plugin guard refuses its outcome transition", function()
            local d = declaration()
            d.processes[1].states[3] = { id = "build", category = "started", kind = "automated",
                run = { stage = "build", on_pass = "finish" } }
            d.processes[1].transitions[1].from = { "build" }
            d.processes[1].transitions[2] = { id = "start", from = { "open" }, to = "build" }
            local h = fixture.board({ declaration = d })
            local item = steps.create(h, "task", { estimate = 1 })
            test.eq(steps.one(h, { op = "transition", item = item, transition = "start" }).status, "applied")
            local result = assert(h.call("report", { item = item, visit = 2, attempt = 1, outcome = "passed",
                outputs = { artifact = "build-42" } })).outcomes[1]

            test.eq(result.status, "applied")
            test.eq(result.findings[1].code, "estimate_required")
            test.eq(assert(steps.get(h, item)).item.state, "build")
            local run = assert(h.call("list_stage_runs", { item = { id = item } })).stage_runs[1]
            test.eq(run.outcome, "passed")
            test.eq(run.outputs.artifact, "build-42")
        end)
        test.it("persists state invariant failures and outages as findings without stalling the fold", function()
            local d = declaration()
            d.processes[1].states[1].invariants = { "app:model_guard" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 1 })
            test.eq(steps.get(h, id).item.findings[1].code, "estimate_required")
            test.eq(steps.one(h, { op = "set", item = id, values = { estimate = -1 } }).status, "applied")
            test.eq(steps.get(h, id).item.findings[1].code, "guard_unavailable")
            test.eq(steps.one(h, { op = "set", item = id, values = { estimate = 2 } }).status, "applied")
            test.eq(#steps.get(h, id).item.findings, 0)
        end)
        test.it("writes invariant findings into the item event", function()
            local d = declaration()
            d.processes[1].states[1].invariants = { "app:model_guard" }
            local h = fixture.board({ declaration = d })
            local item = steps.create(h, "task", { estimate = 1 })
            local written: { findings: { domain.Finding }? }? = nil
            for _, event in ipairs(steps.events(h)) do
                if event.type == "kickside.work.events:item.created" and event.body.item == item then
                    written = event.body :: { findings: { domain.Finding }? }
                end
            end
            test.not_nil(written and written.findings)
            test.eq(assert(assert(written).findings)[1].code, "estimate_required")
        end)
        test.it("replays the same findings after the plugin guard is removed", function()
            local d = declaration()
            d.processes[1].states[1].invariants = { "app:model_guard" }
            local h = fixture.board({ declaration = d })
            local item = steps.create(h, "task", { estimate = 1 })
            local events = steps.events(h) :: { storage.RawEvent }
            local events_head = events[#events].seq :: integer
            local replay_board = fixture.board({ bare = true })
            local function replay(): ({ domain.Finding }?, error?)
                return database.with_db(function(db, dialect): ({ domain.Finding }?, error?)
                    local tx, begin_err = db:begin()
                    if begin_err or not tx then return nil, begin_err end
                    local _, err = board_fold.fold(tx, dialect, 100, replay_board.id, events, events_head, 5000)
                    local projected: domain.Item?, read_err: error?
                    if not err then projected, read_err = item_repo.get(tx, replay_board.id, item) end
                    local _, rollback_err = tx:rollback()
                    return projected and projected.findings, err or read_err or rollback_err
                end)
            end
            local installed = assert(replay())
            local current = assert(registry.current_version())
            local changes = assert(registry.snapshot()):changes()
            changes:delete("app:model_guard")
            assert(changes:apply())
            local findings, err = replay()
            assert(registry.apply_version(current))
            test.is_nil(err)
            test.eq(findings and findings[1] and findings[1].code, "estimate_required")
            test.eq(findings and findings[1].message, installed[1].message)
        end)
        test.it("records a rollup-only invariant finding after advance", function()
            local d = declaration()
            d.fields[2] = { code = "estimate", type = "rollup", of = "children", fn = "sum", field = "points", form = "int" }
            d.fields[7] = { code = "points", form = "int" }
            d.item_types = {
                { id = "holder", process = "delivery", fields = { "estimate" } },
                { id = "source", process = "source", fields = { "points" }, parent_types = { false, "holder" } },
            }
            d.processes[1].states[1].invariants = { "app:model_guard" }
            d.processes[2] = { id = "source", initial = "open", states = { { id = "open", category = "started" } } }
            local h = fixture.board({ declaration = d })
            local item = steps.create(h, "holder")
            local version = steps.version(h, item)
            test.eq(#steps.get(h, item).item.findings, 0)
            steps.create(h, "source", { points = 1 }, item)
            test.eq(steps.get(h, item).item.values.estimate, 1)
            local _, err = h.call("direct", {
                target = "kickside.work.jobs:advance", input = { payload = { board_id = h.id, item = item }, job = {} },
            })
            if err then
                test.eq(err:kind(), errors.CONFLICT, steps.detail(err))
                test.eq(err:details().code, "head_changed")
            end
            assert(h.call("settle", {}))
            local checked = false
            for _, event in ipairs(steps.events(h)) do
                if event.type == "kickside.work.events:item.checked" and event.body.item == item then
                    test.eq(event.body.findings[1].code, "estimate_required")
                    checked = true
                end
            end
            test.is_true(checked)
            test.eq(steps.get(h, item).item.findings[1].code, "estimate_required")
            test.eq(steps.version(h, item), version)
        end)
        test.it("supplies live caller groups to a guard without field or visibility restrictions", function()
            local d = declaration()
            d.processes[1].transitions[1].guards = { "app:model_group_guard" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 2 })
            test.eq(#assert(steps.get(h, id, { "transitions" })).transitions, 1)
            local db = assert(database.open())
            assert(db:execute("DELETE FROM app_user_groups WHERE user_id=$1 AND group_id=$2", { h.actor:id(), "app.security:work_test" }))
            db:release()
            test.eq(#steps.get(h, id, { "transitions" }).transitions, 0)
            local denied = steps.one(h, { op = "transition", item = id, transition = "finish" })
            test.eq(denied.status, "denied")
            test.eq(denied.findings[1].code, "model_group_required")
        end)
        test.it("supplies the board execution identity's groups to state invariant checks", function()
            local d = declaration()
            d.processes[1].states[1].invariants = { "app:model_group_guard" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 2 })
            test.eq(#steps.get(h, id).item.findings, 0)
        end)
        test.it("denies a guard's declared private input under the caller's field access", function()
            local d = declaration()
            d.fields[2].access = { read = { { group = "app.security:work_admin" } } }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 2 })
            local call, member = fixture.user(h, nil, true)
            assert(h.call("grant", { subject_id = member, mask = 3 }))
            test.is_nil(assert(call("get", { item = { id = id } })).item.values.estimate)
            local _, err = call("get", { item = { id = id }, include = { "transitions" } })
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            test.eq(err:details().code, "field_denied")
            local result = assert(call("apply", { ops = { { op = "transition", item = id, transition = "finish" } } }))
            test.eq(result.outcomes[1].status, "denied")
            test.eq(result.outcomes[1].findings[1].code, "field_denied")
        end)
        test.it("resolves bounded named operands through the activated caller seam", function()
            local d = declaration()
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 2 })
            steps.create(h, "task", { estimate = 3 })
            local page = assert(h.call("query", { where = { field = "estimate", op = "in", value = { ["$operand"] = { id = "app:model_operand", config = { value = 2 } } } } }))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, id)
            local unactivated = fixture.board()
            local _, err = unactivated.call("query", { where = { field = "estimate", op = "eq", value = { ["$operand"] = { id = "app:model_operand" } } } })
            test.not_nil(err)
            test.eq(err:details().code, "plugin_seam_unowned")
        end)
        test.it("resolves a scalar named operand through the field's ordinary form", function()
            local h = fixture.board({ declaration = declaration() })
            local id = steps.create(h, "task", { estimate = 2 })
            steps.create(h, "task", { estimate = 3 })
            local page = assert(h.call("query", { where = { field = "estimate", op = "eq",
                value = { ["$operand"] = { id = "app:model_operand", config = { value = 2, scalar = true, require_ref = true } } } } }))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, id)
        end)
        test.it("returns a native error when a guard returns findings outside the declared list shape", function()
            local h = fixture.board({ declaration = declaration() })
            local id = steps.create(h, "task", { estimate = 1000 })
            local _, err = h.call("get", { item = { id = id }, include = { "transitions" } })
            test.not_nil(err)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "guard_result_invalid")
        end)
        test.it("searches activated resolvers through the shared predicate language", function()
            local d = declaration()
            d.scopes = { "app:model_search" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task")
            test.eq(#assert(h.call("query", { where = { match = id } })).items, 1)
            test.eq(#assert(h.call("query", { where = { ["not"] = { match = id } } })).items, 0)
            test.eq(#assert(h.call("query", { where = { match = "no such item" } })).items, 0)
            local plain = fixture.board()
            local _, err = plain.call("query", { where = { match = id } })
            test.eq(err:details().code, "search_unavailable")
            _, err = plain.call("apply_schema", { declaration = { scopes = { "app:model_search" } } })
            test.eq(err:details().code, "plugin_seam_in_use")
        end)
        test.it("enforces a resolver search scope's declared board access", function()
            local d = declaration()
            d.scopes = { "app:model_search_admin_ids" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task")
            test.eq(#assert(h.call("query", { where = { match = id } })).items, 1)
            local call, actor = fixture.user(h, nil, true)
            assert(h.call("grant", { subject_id = actor, mask = 1 }))
            test.eq(#assert(call("query", {})).items, 1)
            local _, err = call("query", { where = { match = id } })
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            test.eq(err:details().code, "scope_access_denied")
        end)
        test.it("admits a resolver reading unindexed public fields", function()
            local d = declaration()
            d.fields[1].index = "none"
            d.scopes = { "app:model_search_field_ids" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { title = "Unindexed title" })
            local call, actor = fixture.user(h, nil, true)
            assert(h.call("grant", { subject_id = actor, mask = 1 }))
            local page, err = call("query", { where = { match = id } })
            assert(page, steps.detail(err))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, id)
        end)
        test.it("refuses search scope adoption with restricted or absent inputs", function()
            local d = declaration()
            local h = fixture.board({ declaration = d })
            d.scopes = { "app:model_search_field_ids" }
            d.fields[1].access = { read = { { user = h.actor:id() } } }
            local _, err = h.call("plan_schema", { declaration = d })
            test.not_nil(err)
            test.eq(err:details().code, "search_field_restricted")
            d.remove = { fields = { "title" } }
            table.remove(d.fields :: { { [string]: unknown } }, 1)
            for _, item_type in ipairs(d.item_types :: { { fields: { string } } }) do
                table.remove(item_type.fields, 1)
            end
            local _, missing = h.call("plan_schema", { declaration = d })
            test.not_nil(missing)
            test.eq(missing:details().code, "search_field_unknown")
        end)
        test.it("resolves search ids as the caller and intersects ordinary predicates", function()
            local d = declaration()
            d.scopes = { "app:model_search_ids" }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task", { estimate = 2 })
            steps.create(h, "task", { estimate = 3 })
            local page = assert(h.call("query", { where = { ["and"] = { { match = id }, { field = "estimate", op = "eq", value = 2 } } } }))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, id)
            test.eq(#assert(h.call("query", { where = { ["and"] = { { match = id }, { field = "estimate", op = "eq", value = 3 } } } })).items, 0)
            local _, err = h.call("query", { where = { match = "unavailable" } })
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "search_offline")
        end)
    end)
end
return { run = test.run_cases(define) }
