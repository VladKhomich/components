-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local operations = require("operation_steps")
local sql = require("sql")
local registry = require("registry")
local json = require("json")
local tables = require("tables")
type Map = { [string]: unknown }
local call, grant, gate = operations.call, operations.grant, operations.gate
local moved, request = operations.moved, operations.move_request

local function define()
    test.describe("bulk and move declared boundaries", function()
        test.after_each(operations.cleanup)
        test.it("requires source WRITE as well as DELETE to plan a move", function()
            local a, b = operations.board(), operations.board()
            local id = steps.create(a, "task")
            local member, user = fixture.user(a, nil, true)
            assert(a.call("grant", { subject_id = user, mask = 5 }))
            assert(b.call("grant", { subject_id = user, mask = 3 }))
            local _, err = member("plan_move", request(b, id, "write-boundary"))
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            test.eq(call(b, "count", {}).total, 0)
        end)
        test.it("admits a source WRITE DELETE holder and a target WRITE holder without requiring READ", function()
            local a, b = operations.board(), operations.board()
            gate(a, true)
            local id = steps.create(a, "task", { estimate = 4 })
            local member, user = fixture.user(a, nil, true)
            assert(a.call("grant", { subject_id = user, mask = 6 }))
            assert(b.call("grant", { subject_id = user, mask = 2 }))
            local plan, err = member("plan_move", request(b, id, "write-only"))
            assert(not err and plan, steps.detail(err))
            test.is_true(plan.allowed)
            local started, serr = member("move", request(b, id, "write-only"))
            assert(not serr and started, steps.detail(serr))
            steps.wait_for("write-only move", function(): boolean return call(a, "move_status", { move_id = started.move_id }).status == "done" end)
            test.is_nil(started.item)
            test.eq(call(b, "query", {}).items[1].values.estimate, 4)
        end)
        test.it("drops explicitly omitted private fields without reading or carrying their values", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.fields[1].access = { read = { { user = "another-user" } } }
            local a, b = operations.board({ declaration = d }), operations.board()
            local id = steps.create(a, "task", { title = "private", estimate = 4 })
            local member, user = fixture.user(a, nil, true)
            assert(a.call("grant", { subject_id = user, mask = 7 }))
            assert(b.call("grant", { subject_id = user, mask = 3 }))
            local input = request(b, id, "drop")
            local refused, err = member("plan_move", input)
            assert(not err and refused, steps.detail(err))
            test.is_false(refused.allowed)
            test.eq(refused.findings[1].code, "move_field_denied")
            input.map.fields.title = false
            local plan, perr = member("plan_move", input)
            assert(not perr and plan, steps.detail(perr))
            test.is_true(plan.allowed)
            test.is_nil(plan.items[1].values.title)
            test.eq(plan.items[1].values.estimate, 4)
        end)
        test.it("moves the live subtree while leaving trashed descendants in the source", function()
            local a, b = operations.board(), operations.board()
            grant(a, b); gate(a, true)
            local root = steps.create(a, "task")
            local live = steps.create(a, "task", { title = "live" }, root)
            local trash = steps.create(a, "task", { title = "trash" }, root)
            test.eq(steps.one(a, { op = "delete", item = trash }).status, "applied")
            local plan = call(a, "plan_move", request(b, root, "live-subtree"))
            test.is_true(plan.allowed)
            test.eq(#plan.items, 2)
            local result = moved(a, request(b, root, "live-subtree"))
            test.eq(result.processed, 2)
            local mapping: Map = {}
            for _, item in ipairs(plan.items) do mapping[item.from] = item.item end
            test.not_nil(mapping[live])
            test.eq(call(a, "get", { item = { id = trash } }).item.life, "trashed")
        end)
        test.it("moves a nested subtree through the deepest allowed level in parent order", function()
            local a, b = operations.board(), operations.board()
            grant(a, b); gate(a, true)
            local ancestor = steps.create(a, "task")
            local root = steps.create(a, "task", nil, ancestor)
            local sibling = steps.create(a, "task", nil, ancestor)
            local branch = steps.create(a, "task", nil, root)
            local other = steps.create(a, "task", nil, root)
            local middle = steps.create(a, "task", nil, branch)
            local leaf = steps.create(a, "task", { title = "deep leaf" }, middle)
            local leaf_key = call(a, "get", { item = { id = leaf } }).item.key
            local input = request(b, root, "deep-subtree")
            local plan = call(a, "plan_move", input)
            test.is_true(plan.allowed)
            local first, second = branch, other
            if other < branch then first, second = other, branch end
            local expected = { root, first, second, middle, leaf }
            local parent = { [branch] = root, [other] = root, [middle] = branch, [leaf] = middle }
            local copied: { [string]: string } = {}
            test.eq(#plan.items, #expected)
            for i, id in ipairs(expected) do
                local item = plan.items[i]
                test.eq(item.from, id)
                local source_parent = parent[id]
                if source_parent then
                    test.not_nil(copied[source_parent])
                    test.eq(item.parent, copied[source_parent])
                else
                    test.is_nil(item.parent)
                end
                copied[id] = item.item
            end
            test.eq(moved(a, input).processed, #expected)
            local relocated = call(a, "get", { item = { key = leaf_key } }).item
            test.eq(relocated.board_id, b.id)
            test.eq(relocated.values.title, "deep leaf")
            test.eq(call(a, "get", { item = { id = sibling } }).item.parent, ancestor)
        end)
        test.it("refuses invalid mapped states entry requirements WIP field collisions and parent types", function()
            local a = operations.board()
            local id = steps.create(a, "task", { estimate = 3, labels = { "label" } })
            local d = fixture.declaration(fixture.fresh_prefix())
            d.processes[1].states[1].require = { "title" }
            local b = operations.board({ declaration = d })
            grant(a, b)
            local bad_state = request(b, id, "state")
            bad_state.map.state.open = "missing"
            test.is_false(call(a, "plan_move", bad_state).allowed)
            test.is_false(call(a, "plan_move", request(b, id, "entry")).allowed)
            local collision = request(b, id, "collision")
            collision.map.fields.labels = "estimate"
            local plan = call(a, "plan_move", collision)
            test.is_false(plan.allowed)
            test.eq(plan.findings[1].code, "move_field_collision")
            local limited = fixture.declaration(fixture.fresh_prefix())
            limited.policy = { wip = { open = { limit = 0, hard = true } } }
            local c = operations.board({ declaration = limited })
            grant(a, c)
            local wip = call(a, "plan_move", request(c, id, "wip"))
            test.is_false(wip.allowed)
            test.eq(wip.findings[1].code, "wip_limit")
            steps.create(a, "task", nil, id)
            local hierarchy = request(b, id, "parent")
            hierarchy.map.type.task = "story"
            test.is_false(call(a, "plan_move", hierarchy).allowed)
            test.eq(call(b, "count", {}).total, 0)
            test.eq(call(c, "count", {}).total, 0)
        end)
        test.it("resumes the same frozen move after authority returns without duplicating its import", function()
            local a, b = operations.board(), operations.board()
            grant(a, b); gate(a)
            local id = steps.create(a, "task", { title = "frozen" })
            local input = request(b, id, "authority")
            local started = call(a, "move", input)
            steps.wait_for("target import", function(): boolean return call(b, "count", {}).total == 1 end)
            assert(b.call("revoke", { subject_id = a.actor:id() }))
            local status: Map = {}
            steps.wait_for("authority refusal", function(): boolean
                status = call(a, "move_status", { move_id = started.move_id })
                return status.status == "failed"
            end)
            test.not_nil(status.error_code)
            local db = assert(sql.get("app:db"))
            local row = assert(db:query("SELECT actor_context FROM kickside_work_operation WHERE board_id=$1 AND operation_id=$2", { a.id, started.move_id }))[1]
            local identity = assert(json.decode(row.actor_context))
            identity.captured_at = "2000-01-01T00:00:00Z"
            assert(db:execute("UPDATE kickside_work_operation SET actor_context=$1 WHERE board_id=$2 AND operation_id=$3", { json.encode(identity), a.id, started.move_id }))
            steps.ensure_retention_position(db)
            assert(db:execute("UPDATE kickside_work_retention SET orphan_after='~',board_after=$1,inclusive=1,board_scan='all',board_through=NULL,discovery_turn=0 WHERE owner_id='work'", { a.id }))
            db:release()
            steps.retention_sweep()
            test.eq(call(a, "move_status", { move_id = started.move_id }).status, "failed")
            grant(a, b); gate(a, true)
            local resumed = call(a, "move", input)
            test.eq(resumed.move_id, started.move_id)
            local target_id=call(b, "query", {}).items[1].id
            test.eq(resumed.item, target_id)
            steps.wait_for("resumed move", function(): boolean return call(a, "count", {}).total == 0 end)
            test.eq(call(b, "count", {}).total, 1)
            test.eq(call(b, "get", { item = { id = target_id } }).item.values.title, "frozen")
        end)
        test.it("rejects nonpopulation bulk queries and templates before creating durable work", function()
            local h = operations.board()
            for _, query in ipairs({ { order = { field = "estimate" } }, { group_by = "state" }, { after = { id = "x" } }, { limit = 1 } }) do
                local _, err = h.call("bulk", { key = "invalid", query = query, ops_template = { { op = "delete" } } })
                test.not_nil(err)
                test.eq(err:kind(), errors.INVALID)
            end
            for _, template in ipairs({ { op = "create", type = "task" }, { op = "delete", item = "x" } }) do
                local _, err = h.call("bulk", { key = "invalid", query = {}, ops_template = { template } })
                test.not_nil(err)
                test.eq(err:kind(), errors.INVALID)
            end
            local db = assert(sql.get("app:db"))
            local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_work_operation WHERE board_id = $1", { h.id }))
            db:release()
            test.eq(tonumber(rows[1].n), 0)
        end)
        test.it("caps the filtered scan and starts indexed selections on large boards", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].index = "key"
            local h = operations.board({ declaration = declaration })
            local target = steps.create(h, "task", { title = "needle", estimate = 1 })
            local table_name = tables.names(h.id).item
            local db = assert(sql.get("app:db"))
            local numbers = "WITH RECURSIVE numbers(n) AS (SELECT 100001 UNION ALL SELECT n+1 FROM numbers WHERE n < 300000) "
            local tx = assert(db:begin())
            assert(tx:execute(numbers .. [[INSERT INTO kickside_work_item
                (board_id,item_id,number,type,state,category,process_generation,visit,path,rank,version,life,document,created_seq,updated_seq,created_at,updated_at)
                SELECT $1,'scan-' || n,n+1,'task','open','started',1,1,'/scan-' || n || '/',CAST(n AS text),1,'live','{}',0,0,'','' FROM numbers]], { h.id }))
            assert(tx:execute(numbers .. "INSERT INTO " .. table_name .. [[
                (item_id,number,type,state,category,path,rank,version,life,created_seq,updated_seq,created_at,updated_at)
                SELECT 'scan-' || n,n+1,'task','open','started','/scan-' || n || '/',CAST(n AS text),1,'live',0,0,'','' FROM numbers]], {}))
            assert(tx:commit())
            -- Bring the set-based seed to the same index and visibility state as retained rows.
            if db:type() == sql.type.POSTGRES then
                assert(db:execute("VACUUM (ANALYZE) kickside_work_item", {}))
                assert(db:execute("VACUUM (ANALYZE) " .. table_name, {}))
            end
            db:release()
            local _, err = h.call("bulk", { key = "scan", query = {}, ops_template = { { op = "delete" } } })
            local _, residual_err = h.call("bulk", { key = "residual", query = { where = { field = "title", op = "contains", value = "needle" } }, ops_template = { { op = "delete" } } })
            gate(h, true)
            local started, indexed_err = h.call("bulk", { key = "indexed", query = { where = { field = "estimate", op = "eq", value = 1 } },
                ops_template = { { op = "set", values = { estimate = 2 } } } })
            db = assert(sql.get("app:db"))
            assert(db:execute("DELETE FROM " .. table_name .. " WHERE item_id LIKE 'scan-%'", {}))
            assert(db:execute("DELETE FROM kickside_work_item WHERE board_id = $1 AND item_id LIKE 'scan-%'", { h.id }))
            local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_work_operation WHERE board_id = $1 AND key IN ('scan','residual')", { h.id }))
            db:release()
            test.not_nil(err)
            test.not_nil(residual_err)
            for _, failure in ipairs({ err, residual_err }) do
                test.eq(failure:kind(), errors.INVALID, steps.detail(failure))
                test.eq(failure:details().code, "bulk_selection_limit")
            end
            test.eq(tonumber(rows[1].n), 0)
            assert(started, steps.detail(indexed_err))
            test.eq(started.total, 1)
            test.eq(operations.finished(h, started.bulk_id).status, "done")
            test.eq(steps.get(h, target).item.values.estimate, 2)
        end)
        test.it("refuses bulk selection while an index required by its query is unfinished", function()
            local h = operations.board()
            steps.create(h, "task", { estimate = 1 })
            local db = assert(sql.get("app:db"))
            assert(db:execute([[INSERT INTO kickside_work_job (board_id,job_id,job_type,key,status)
                VALUES ($1,'unfinished','reindex','{"fields":["estimate"]}','pending')]], { h.id }))
            db:release()
            local _, err = h.call("bulk", { key = "index", query = { where = { field = "estimate", op = "eq", value = 1 } }, ops_template = { { op = "delete" } } })
            db = assert(sql.get("app:db"))
            assert(db:execute("DELETE FROM kickside_work_job WHERE board_id = $1 AND job_id = 'unfinished'", { h.id }))
            local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_work_operation WHERE board_id = $1", { h.id }))
            db:release()
            test.not_nil(err)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "projection_pending")
            test.eq(tonumber(rows[1].n), 0)
        end)
        test.it("keeps execution identity on the private owner and only its locator in the durable job", function()
            local h = operations.board()
            gate(h)
            steps.create(h, "task", { estimate = 1 })
            local started = operations.bulk(h, "private-owner")
            local db = assert(sql.get("app:db"))
            local jobs = assert(db:query("SELECT job_type,payload FROM kickside_job WHERE id = $1", { started.job_id }))
            local owners = assert(db:query("SELECT actor_id,actor_context FROM kickside_work_operation WHERE board_id = $1 AND operation_id = $2", { h.id, started.bulk_id }))
            db:release()
            gate(h, true)
            test.eq(jobs[1].job_type, "kickside.work.jobs:bulk")
            local payload = jobs[1].payload
            if type(payload) == "string" then payload = assert(json.decode(payload)) end
            test.eq(payload.board_id, h.id)
            test.eq(payload.operation_id, started.bulk_id)
            local n = 0
            for _ in pairs(payload) do n = n + 1 end
            test.eq(n, 2)
            test.eq(owners[1].actor_id, h.actor:id())
            test.not_nil(owners[1].actor_context)
            test.eq(operations.finished(h, started.bulk_id).status, "done")
        end)
        test.it("splits several templates across apply commands while counting every operation once", function()
            local h = operations.board()
            gate(h, true)
            local ops: { Map } = {}
            for _ = 1, 75 do ops[#ops + 1] = { op = "create", type = "task", values = { estimate = 1 } } end
            call(h, "apply", { ops = ops })
            local start = call(h, "bulk", { key = "templates", query = {}, ops_template = {
                { op = "set", values = { estimate = 2 } }, { op = "set", values = { title = "bulk" } }, { op = "set", values = { estimate = 3 } },
            } })
            local result = operations.finished(h, start.bulk_id)
            test.eq(result.status, "done")
            test.eq(result.processed, 75)
            test.eq(result.applied, 225)
            test.eq(call(h, "count", { where = { field = "estimate", op = "eq", value = 3 } }).total, 75)
        end)
        test.it("finishes an executing page on cancellation and emits its final cancelled progress", function()
            local h = operations.board()
            gate(h, true)
            local ops: { Map } = {}
            for _ = 1, 75 do ops[#ops + 1] = { op = "create", type = "task", values = { estimate = 1 } } end
            call(h, "apply", { ops = ops })
            operations.page_gate(h, false)
            local started = call(h, "bulk", { key = "cancel-page", query = {}, ops_template = {
                { op = "set", values = { estimate = 2 } }, { op = "set", values = { title = "bulk" } }, { op = "set", values = { estimate = 3 } },
            } })
            steps.wait_for("executing bulk page", function(): boolean
                local handle = assert(sql.get("app:db"))
                local rows = assert(handle:query("SELECT arrived FROM work_bulk_page_gate WHERE board_id = $1", { h.id }))
                handle:release()
                return tonumber(rows[1].arrived) == 1
            end)
            test.eq(call(h, "cancel_bulk", { bulk_id = started.bulk_id }).status, "cancelled")
            local db = assert(sql.get("app:db"))
            assert(db:execute("UPDATE work_bulk_page_gate SET released = 1 WHERE board_id = $1", { h.id }))
            db:release()
            local result: Map = {}
            steps.wait_for("cancelled page boundary", function(): boolean
                result = call(h, "bulk_status", { bulk_id = started.bulk_id })
                return result.processed == 75
            end)
            test.eq(result.status, "cancelled")
            test.eq(result.applied, 225)
            local last: Map = {}
            steps.wait_for("page progress event", function(): boolean
                for _, event in ipairs(steps.events(h)) do if event.type == "kickside.work.events:bulk.progress" then last = event.body end end
                return last.processed == 75
            end)
            test.eq(last.processed, 75)
            test.eq(last.status, "cancelled")
        end)
        test.it("replays accepted chunks after an interrupted page without duplicate mutations or counts", function()
            local h = operations.board()
            gate(h, true)
            local ops: { Map } = {}
            for _ = 1, 75 do ops[#ops + 1] = { op = "create", type = "task", values = { estimate = 1 } } end
            call(h, "apply", { ops = ops })
            operations.page_gate(h, true)
            local started = call(h, "bulk", { key = "interrupted-page", query = {}, ops_template = {
                { op = "set", values = { estimate = 2 } }, { op = "set", values = { title = "bulk" } }, { op = "set", values = { estimate = 3 } },
            } })
            local result = operations.finished(h, started.bulk_id)
            test.eq(result.status, "done")
            test.eq(result.processed, 75)
            test.eq(result.applied, 225)
            for _, item in ipairs(call(h, "query", {}).items) do
                test.eq(item.version, 4)
                test.eq(item.values.estimate, 3)
            end
        end)
        test.it("resolves moved external relation targets under the destination's live authority", function()
            local a, b, c = operations.board(), operations.board(), operations.board()
            grant(a, b); grant(a, c); gate(a, true)
            local peer = steps.create(a, "task")
            local first = moved(a, request(b, peer, "external"))
            local holder = steps.create(a, "task")
            test.eq(steps.one(a, { op = "link", item = holder, type = "blocks", target = { board = a.id, item = peer } }).status, "applied")
            local links = call(a, "list_links", { item = { id = holder } }).links
            test.eq(links[1].target.board, b.id)
            test.eq(links[1].target.item, first.item)
            local member, user = fixture.user(a, nil, true)
            assert(a.call("grant", { subject_id = user, mask = 7 }))
            assert(c.call("grant", { subject_id = user, mask = 3 }))
            local plan, err = member("plan_move", request(c, holder, "live-external"))
            assert(not err and plan, steps.detail(err))
            test.is_false(plan.allowed)
            assert(b.call("grant", { subject_id = user, mask = 1 }))
            plan, err = member("plan_move", request(c, holder, "live-external"))
            assert(not err and plan, steps.detail(err))
            test.is_true(plan.allowed)
            test.eq(plan.links[1].target.item, first.item)
        end)
        test.it("retains identity tombstones without the moved document or process working data", function()
            local a, b = operations.board(), operations.board()
            grant(a, b); gate(a, true)
            local id = steps.create(a, "task", { title = "moved" })
            moved(a, request(b, id, "identity-tombstone"))
            local db = assert(sql.get("app:db"))
            local rows = assert(db:query("SELECT item_id,number,life,document,process_data,findings FROM kickside_work_item WHERE board_id = $1 AND item_id = $2", { a.id, id }))
            db:release()
            test.eq(rows[1].item_id, id)
            test.eq(rows[1].life, "purged")
            for _, name in ipairs({ "document", "process_data", "findings" }) do test.is_nil(next(assert(json.decode(rows[1][name])))) end
        end)
        test.it("recomputes source relation aggregates when a linked item moves to another board", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.fields[#d.fields + 1] = { code = "linked", type = "rollup", form = "int", of = "blocks", fn = "count" }
            d.item_types[3].fields[#d.item_types[3].fields + 1] = "linked"
            local a, b = operations.board({ declaration = d }), operations.board()
            grant(a, b); gate(a, true)
            local peer = steps.create(a, "task")
            local holder = steps.create(a, "task")
            test.eq(steps.one(a, { op = "link", item = holder, type = "blocks", target = { item = peer } }).status, "applied")
            test.eq(call(a, "get", { item = { id = holder } }).item.values.linked, 1)
            moved(a, request(b, peer, "relation-aggregate"))
            test.eq(call(a, "get", { item = { id = holder } }).item.values.linked, 0)
        end)
        test.it("derives counters formulas and rank from the target board", function()
            local function declaration(offset: integer): Map
                local d = fixture.declaration(fixture.fresh_prefix())
                d.fields[#d.fields + 1] = { code = "calculated", type = "formula", form = "int", expression = "estimate + " .. offset }
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "calculated"
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "number"
                return d
            end
            local a, b = operations.board({ declaration = declaration(1) }), operations.board({ declaration = declaration(10) })
            grant(a, b); gate(a, true)
            steps.create(b, "task", { estimate = 0 })
            steps.create(b, "task", { estimate = 0 })
            local id = steps.create(a, "task", { estimate = 3 })
            local before = call(a, "get", { item = { id = id } }).item
            test.eq(before.values.number, 1)
            test.eq(before.values.calculated, 4)
            local result = moved(a, request(b, id, "derived"))
            local after = call(b, "get", { item = { id = result.item } }).item
            test.eq(after.values.number, 3)
            test.eq(after.values.calculated, 13)
            test.not_nil(after.rank)
            test.eq(after.key, b.prefix .. "-3")
        end)
        test.it("keeps aliases for every prefix held by the source board", function()
            local a, b = operations.board(), operations.board()
            grant(a, b); gate(a, true)
            local id = steps.create(a, "task")
            local old = call(a, "get", { item = { id = id } }).item.key
            local prefix = fixture.fresh_prefix()
            call(a, "apply_schema", { declaration = { key_prefix = prefix } })
            local current = call(a, "get", { item = { id = id } }).item.key
            local result = moved(a, request(b, id, "prefixes"))
            test.eq(call(a, "get", { item = { key = old } }).item.id, result.item)
            test.eq(call(a, "get", { item = { key = current } }).item.id, result.item)
        end)
        test.it("refuses hidden live descendants and subtrees beyond 5000 items without partial import", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.fields[#d.fields + 1] = { code = "level", form = "text", index = "key" }
            d.item_types[3].fields[#d.item_types[3].fields + 1] = "level"
            d.visibility = { field = "level", bypass = "admin", levels = { { id = "private", holders = { { user = "another-user" } } } } }
            local a, b = operations.board({ declaration = d }), operations.board()
            grant(a, b)
            local root = steps.create(a, "task")
            steps.create(a, "task", { level = "private" }, root)
            local member, user = fixture.user(a, nil, true)
            assert(a.call("grant", { subject_id = user, mask = 7 }))
            assert(b.call("grant", { subject_id = user, mask = 3 }))
            local hidden, herr = member("plan_move", request(b, root, "hidden"))
            assert(not herr and hidden, steps.detail(herr))
            test.is_false(hidden.allowed)
            test.eq(hidden.findings[1].code, "move_subtree_unavailable")
            local large = steps.create(a, "task")
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local ancestors = tables.names(a.id).set
            assert(tx:execute([[WITH RECURSIVE numbers(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM numbers WHERE n < 5000)
                INSERT INTO kickside_work_item (board_id,item_id,number,type,state,category,process_generation,visit,parent_id,path,version,life,document,created_seq,updated_seq,created_at,updated_at)
                SELECT $1,'subtree-' || n,n+100,'task','open','started',1,1,$2,'/' || $2 || '/subtree-' || n || '/',1,'live','{}',0,0,'','' FROM numbers]], { a.id, large }))
            assert(tx:execute("INSERT INTO " .. ancestors .. [[ (item_id,col,value_key)
                SELECT item_id,'path_under',parent_id FROM kickside_work_item WHERE board_id=$1 AND parent_id=$2]], { a.id, large }))
            assert(tx:commit())
            db:release()
            local plan = call(a, "plan_move", request(b, large, "large"))
            db = assert(sql.get("app:db"))
            tx = assert(db:begin())
            assert(tx:execute("DELETE FROM " .. ancestors .. " WHERE col='path_under' AND value_key=$1", { large }))
            assert(tx:execute("DELETE FROM kickside_work_item WHERE board_id = $1 AND item_id LIKE 'subtree-%'", { a.id }))
            assert(tx:commit())
            db:release()
            test.is_false(plan.allowed)
            test.eq(plan.findings[1].code, "move_subtree_limit")
            test.eq(call(b, "count", {}).total, 0)
        end)
        test.it("reports completion only after its final progress fact commits", function()
            local h = operations.board()
            gate(h, true)
            steps.create(h, "task", { estimate = 1 })
            local db = assert(sql.get("app:db"))
            assert(db:execute("CREATE TABLE IF NOT EXISTS work_bulk_progress_gate (board_id TEXT PRIMARY KEY, arrived INTEGER NOT NULL, released INTEGER NOT NULL)"))
            assert(db:execute("INSERT INTO work_bulk_progress_gate VALUES ($1,0,0)", { h.id }))
            db:release()
            local start = operations.bulk(h, "completion-fact")
            steps.wait_for("pending progress fact", function(): boolean
                local handle = assert(sql.get("app:db"))
                local rows = assert(handle:query("SELECT arrived FROM work_bulk_progress_gate WHERE board_id = $1", { h.id }))
                handle:release()
                return tonumber(rows[1].arrived) == 1
            end)
            local pending = call(h, "bulk_status", { bulk_id = start.bulk_id })
            db = assert(sql.get("app:db"))
            assert(db:execute("UPDATE work_bulk_progress_gate SET released = 1 WHERE board_id = $1", { h.id }))
            db:release()
            test.eq(pending.status, "running")
            test.eq(operations.finished(h, start.bulk_id).status, "done")
        end)
        for _, scenario in ipairs({
            { name = "an empty selection", total = 0, applied = 0 },
            { name = "an all-unchanged selection", total = 1, applied = 0 },
            { name = "a changing page followed by an unchanged final page", total = 201, applied = 1 },
        }) do
            test.it("publishes exactly one terminal bulk progress event for " .. scenario.name, function()
                local h = operations.board()
                gate(h, true)
                local ids: { string } = {}
                for first = 1, scenario.total, 200 do
                    local ops: { Map } = {}
                    for _ = first, math.min(first + 199, scenario.total) do
                        ops[#ops + 1] = { op = "create", type = "task", values = { estimate = 2 } }
                    end
                    for _, outcome in ipairs(call(h, "apply", { ops = ops }).outcomes) do
                        ids[#ids + 1] = outcome.item
                    end
                end
                if scenario.applied > 0 then
                    table.sort(ids)
                    test.eq(steps.one(h, { op = "set", item = ids[1], values = { estimate = 1 } }).status, "applied")
                end
                local started = call(h, "bulk", { key = "terminal-progress", query = {},
                    ops_template = { { op = "set", values = { estimate = 2 } } } })
                local finished = operations.finished(h, started.bulk_id)
                test.eq(finished.status, "done")
                test.eq(finished.applied, scenario.applied)
                test.eq(finished.unchanged, scenario.total - scenario.applied)
                local port = assert(registry.get("kickside.work.events:bulk_progress_port"))
                local schema = assert(registry.get(port.data.event)).data.schema
                local terminal = {}
                for _, event in ipairs(steps.events(h)) do
                    if event.type == port.data.event and event.body.operation_id == started.bulk_id and event.body.status == "done" then
                        terminal[#terminal + 1] = event.body
                    end
                end
                test.eq(#terminal, 1)
                test.is_true(json.validate(schema, terminal[1]) == true)
                test.eq(terminal[1].total, scenario.total)
                test.eq(terminal[1].processed, scenario.total)
                test.eq(terminal[1].counts.applied, finished.applied)
                test.eq(terminal[1].counts.unchanged, finished.unchanged)
            end)
        end
        test.it("emits all six object outcome counters from the initial bulk boundary", function()
            local h = operations.board()
            gate(h, true)
            steps.create(h, "task", { estimate = 1 })
            local start = operations.bulk(h, "initial-counts")
            test.eq(operations.finished(h, start.bulk_id).status, "done")
            for _, event in ipairs(steps.events(h)) do
                if event.type == "kickside.work.events:bulk.progress" then
                    for _, name in ipairs({ "applied", "unchanged", "invalid", "denied", "conflict", "unavailable" }) do test.eq(type(event.body.counts[name]), "number") end
                    test.is_true(json.validate(assert(registry.get(event.type)).data.schema, event.body) == true)
                end
            end
        end)
        test.it("closes bulk progress counts and moved document patch schemas", function()
            local progress = assert(registry.get("kickside.work.events:bulk.progress")).data.schema
            local valid = { operation_id = "id", processed = 0, total = 1, status = "running", counts = { applied = 0 } }
            test.is_true(json.validate(progress, valid) == true)
            valid.counts.unrecognized = 1
            test.is_false(json.validate(progress, valid) == true)
            local incoming = assert(registry.get("kickside.work.events:item.moved_in")).data.schema
            local event = { item = "id", type = "task", state = "open", schema_generation = 1, operation_id = "id",
                moved_from = { board = "b", item = "i" }, patch = { { f = 1, v = "text", unrecognized = true } } }
            test.is_false(json.validate(incoming, event) == true)
        end)
    end)
end
return { run = test.run_cases(define) }
