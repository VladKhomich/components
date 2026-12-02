-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local actors = require("actors")
local admission = require("admission")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local registry = require("registry")
local json = require("json")
local jobs = require("jobs")
local clock = require("clock")
local operations = require("operations")
local retention = require("retention")

type Map = { [string]: unknown }
local operation_steps = require("operation_steps")
local call, grant, gate = operation_steps.call, operation_steps.grant, operation_steps.gate
local finished, bulk, moved, move_request = operation_steps.finished, operation_steps.bulk, operation_steps.moved, operation_steps.move_request
local function define()
    test.describe("bulk and board moves", function()
        test.it("freezes the complete matching key set at bulk start and processes pages of 200", function()
            local h = fixture.board()
            gate(h)
            local population: { steps.Map } = {}
            for i = 1, 201 do population[i] = { op = "create", type = "task", values = { estimate = 1 } } end
            steps.apply_batches(h, population)
            local started = bulk(h, "frozen")
            test.eq(started.total, 201)
            local late = steps.create(h, "task", { estimate = 1 })
            gate(h, true)
            local status = finished(h, started.bulk_id)
            test.eq(status.status, "done")
            test.eq(status.processed, 201)
            test.eq(status.applied, 201)
            test.eq((assert(steps.get(h, late))).item.values.estimate, 1)
            test.eq(call(h, "count", { where = { field = "estimate", op = "eq", value = 2 } }).total, 201)
        end)
        test.it("replays bulk keys without reselection and rejects different requests", function()
            local h = fixture.board()
            gate(h, true)
            steps.create(h, "task", { estimate = 1 })
            local first = bulk(h, "same")
            test.eq(finished(h, first.bulk_id).status, "done")
            steps.create(h, "task", { estimate = 1 })
            test.eq(bulk(h, "same").bulk_id, first.bulk_id)
            local _, err = h.call("bulk", { key = "same", query = {}, ops_template = { { op = "delete" } } })
            test.not_nil(err)
            test.eq(err:kind(), errors.CONFLICT)
            test.eq(err:details().code, "idempotency_conflict")
        end)
        test.it("rolls back operation cancellation on the supplied executor", function()
            test.eq(type(operations.cancel), "function")
            local h = fixture.board()
            gate(h)
            local started = bulk(h, "cancel-rollback")
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local cancelled, err = operations.cancel(tx, h.id, started.bulk_id :: string)
            local changed = assert(tx:query("SELECT status FROM kickside_work_operation WHERE board_id=$1 AND operation_id=$2",
                { h.id, started.bulk_id }))[1].status
            assert(tx:rollback())
            db:release()
            test.is_nil(err)
            test.is_true(cancelled)
            test.eq(changed, "cancelled")
            test.eq(call(h, "bulk_status", { bulk_id = started.bulk_id }).status, "pending")
            gate(h, true)
        end)
        test.it("cancels a durable bulk before a page starts and keeps its progress", function()
            local h = fixture.board()
            gate(h)
            local id = steps.create(h, "task", { estimate = 1 })
            local started = bulk(h, "cancel")
            local cancelled = call(h, "cancel_bulk", { bulk_id = started.bulk_id })
            test.eq(cancelled.status, "cancelled")
            gate(h, true)
            test.eq(finished(h, started.bulk_id).processed, 0)
            test.eq((assert(steps.get(h, id))).item.values.estimate, 1)
        end)
        test.it("cancels after a committed page and retains the completed work", function()
            local h = fixture.board()
            gate(h, true)
            local db = assert(sql.get("app:db"))
            assert(db:execute("UPDATE work_deferred_gate SET stop_after = 1 WHERE board_id = $1", { h.id }))
            db:release()
            local population: { steps.Map } = {}
            for i = 1, 201 do population[i] = { op = "create", type = "task", values = { estimate = 1 } } end
            steps.apply_batches(h, population)
            local started = bulk(h, "partial-cancel")
            steps.wait_for("committed bulk page", function(): boolean
                return call(h, "bulk_status", { bulk_id = started.bulk_id }).processed == 200
            end)
            local cancelled = call(h, "cancel_bulk", { bulk_id = started.bulk_id })
            test.eq(cancelled.status, "cancelled")
            test.eq(cancelled.processed, 200)
            gate(h, true)
            test.eq(call(h, "count", { where = { field = "estimate", op = "eq", value = 2 } }).total, 200)
            test.eq(call(h, "count", { where = { field = "estimate", op = "eq", value = 1 } }).total, 1)
        end)
        test.it("runs bulk as the captured caller and checks live grants on execution", function()
            local h = fixture.board()
            local id = steps.create(h, "task", { estimate = 1 })
            local member, member_id = fixture.user(h, "member")
            gate(h, false, member_id)
            assert(h.call("grant", { subject_id = member_id, mask = 3 }))
            local started, err = member("bulk", { key = "caller", query = {}, ops_template = { { op = "set", values = { estimate = 3 } } } })
            assert(not err and started, steps.detail(err))
            assert(h.call("revoke", { subject_id = member_id }))
            gate(h, true)
            test.eq(finished(h, started.bulk_id).status, "failed")
            test.eq((assert(steps.get(h, id))).item.values.estimate, 1)
            assert(h.call("grant", { subject_id = member_id, mask = 3 }))
            local resumed, resume_err = member("bulk", { key = "caller", query = {}, ops_template = { { op = "set", values = { estimate = 3 } } } })
            assert(not resume_err and resumed, steps.detail(resume_err))
            test.eq(resumed.bulk_id, started.bulk_id)
            test.eq(finished(h, started.bulk_id).status, "done")
            test.eq((assert(steps.get(h, id))).item.values.estimate, 3)
        end)
        test.it("executes a bulk for a WRITE holder without requiring board ADMIN", function()
            local h = fixture.board()
            gate(h, true)
            local id = steps.create(h, "task", { estimate = 1 })
            local member, user = fixture.user(h, "member")
            assert(h.call("grant", { subject_id = user, mask = 3 }))
            local started, err = member("bulk", { key = "writer", query = {}, ops_template = { { op = "set", values = { estimate = 3 } } } })
            assert(not err and started, steps.detail(err))
            test.eq(finished(h, started.bulk_id).status, "done")
            test.eq((assert(steps.get(h, id))).item.values.estimate, 3)
        end)
        test.it("protects a durable Bulk from a different caller and records only its owner", function()
            local h = fixture.board()
            gate(h)
            local id = steps.create(h, "task", { estimate = 1 })
            local started = bulk(h, "owner")
            local member = actors.user(false)
            local executor = actors.executor(member, actors.scope(member))
            assert(h.call("grant", { subject_id = member:id(), mask = 3 }))
            local function member_call(op: string, request: unknown): (unknown, error?)
                return executor:call("app:work_call", { op = op, board_id = h.id, request = request })
            end
            local _, status_err = member_call("bulk_status", { bulk_id = started.bulk_id })
            test.eq(assert(status_err):kind(), errors.PERMISSION_DENIED)
            local selection = { where = { field = "estimate", op = "eq", value = 1 } }
            local template = { { op = "set", values = { estimate = 2 } } }
            local _, replay_err = member_call("bulk", { key = "owner", query = selection, ops_template = template })
            test.eq(assert(replay_err):kind(), errors.PERMISSION_DENIED)
            admission.arm(h.id, member:id(), 1)
            local pending = assert(executor:async("app:work_call", { op = "bulk", board_id = h.id,
                request = { key = "owner-race", query = selection, ops_template = template } }))
            steps.wait_for("contender bulk selection", function(): boolean return admission.arrived(h.id) end)
            local competing = bulk(h, "owner-race")
            local _, race_err = admission.finish(h.id, pending)
            test.eq(assert(race_err):kind(), errors.PERMISSION_DENIED)
            test.eq(bulk(h, "owner-race").job_id, competing.job_id)
            steps.wait_for_job(competing.job_id, function(job): boolean
                return job.status == "running" and assert(jobs.get_job(started.job_id)).status == "running"
            end)
            gate(h, true)
            test.eq(finished(h, started.bulk_id).status, "done")
            test.eq(finished(h, competing.bulk_id).status, "done")
            test.eq(assert(steps.get(h, id)).item.values.estimate, 2)
            for _, entry in ipairs(call(h, "list_history", { item = { id = id } }).entries) do
                test.eq(entry.actor, h.actor:id())
            end
        end)
        test.it("retains independent per-item outcomes and the captured actor in bulk history", function()
            local h = fixture.board()
            gate(h, true)
            local a = steps.create(h, "task", { estimate = 1 })
            steps.create(h, "epic")
            local started = call(h, "bulk", { key = "outcomes", query = {}, ops_template = { { op = "set", values = { estimate = 4 } } } })
            local status = finished(h, started.bulk_id)
            test.eq(status.processed, 2)
            test.eq(status.applied, 1)
            test.eq(status.invalid, 1)
            local history = call(h, "list_history", { item = { id = a } })
            local seen = false
            for _, event in ipairs(history.entries) do if event.kind == "set" and event.after == 4 then test.eq(event.actor, h.actor:id()); seen = true end end
            test.is_true(seen)
        end)
        test.it("plans a move without mutation and maps type fields state and relation names", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].code = "summary"
            for _, item_type in ipairs(declaration.item_types) do
                for i, code in ipairs(item_type.fields) do if code == "title" then item_type.fields[i] = "summary" end end
            end
            declaration.processes[1].initial = "new"
            declaration.processes[1].states[1].id = "new"
            declaration.relation_types[1].id = "depends"
            local a, b = fixture.board(), fixture.board({ declaration = declaration })
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task", { title = "mapped", estimate = 4 })
            local peer = steps.create(a, "task")
            test.eq(steps.one(a, { op = "link", item = id, type = "blocks", target = { item = peer } }).status, "applied")
            local request = move_request(b, id, "mapped")
            request.map = { type = { task = "story" }, state = { open = "new" }, fields = { title = "summary", estimate = "estimate" }, relations = { blocks = "depends" } }
            local plan = call(a, "plan_move", request)
            test.is_true(plan.allowed)
            test.eq(#plan.items, 1)
            test.eq(call(b, "count", {}).total, 0)
            local result = moved(a, request)
            local item = call(b, "get", { item = { id = result.item } }).item
            test.eq(item.type, "story")
            test.eq(item.state, "new")
            test.eq(item.values.summary, "mapped")
            test.eq(item.values.estimate, 4)
            test.eq(call(b, "list_links", { item = { id = result.item } }).links[1].type, "depends")
        end)
        test.it("refuses a subtree with more than 5000 outgoing edges before validating mapped links", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            local root = steps.create(a, "task")
            local creates: { steps.Map } = {}
            for i = 1, 100 do creates[i] = { op = "create", type = "task", parent = root } end
            local children = steps.apply_batches(a, creates)
            local targets: { steps.Map } = {}
            for i = 1, 51 do targets[i] = { op = "create", type = "task" } end
            local peers = steps.apply_batches(a, targets)
            local links: { steps.Map } = {}
            for _, source in ipairs(children) do
                for _, peer in ipairs(peers) do
                    links[#links + 1] = { op = "link", item = source.item, type = "blocks",
                        target = { item = peer.item } }
                end
            end
            steps.apply_batches(a, links)
            local plan = call(a, "plan_move", move_request(b, root, "edge-limit"))
            test.is_false(plan.allowed)
            test.eq(plan.findings[1].code, "move_edge_limit")
            test.eq(#plan.links, 0)
            test.eq(call(b, "count", {}).total, 0)
        end)
        test.it("accepts a move plan and command without an optional idempotency key", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task")
            local request = move_request(b, id, "optional")
            request.key = nil
            test.is_true(call(a, "plan_move", request).allowed)
            test.eq(moved(a, request).status, "done")
        end)
        test.it("replans the same move key after the source advances before prepare", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task", { title = "before planning" })
            local request = move_request(b, id, "prepare-race")
            local db = assert(sql.get("app:db"))
            assert(db:execute("CREATE TABLE IF NOT EXISTS work_move_prepare_race (board_id TEXT PRIMARY KEY, item_id TEXT NOT NULL)"))
            assert(db:execute("INSERT INTO work_move_prepare_race (board_id,item_id) VALUES ($1,$2)", { a.id, id }))
            db:release()

            local _, err = a.call("move", request)
            test.not_nil(err)
            test.eq(err:kind(), errors.CONFLICT)
            test.eq(err:details().reason, "head_mismatch")
            test.eq(call(b, "count", {}).total, 0)
            db = assert(sql.get("app:db"))
            local attempts = assert(db:query("SELECT operation_id FROM kickside_work_operation WHERE board_id = $1 AND kind = 'move'", { a.id }))
            db:release()
            test.eq(#attempts, 1)
            local rejected = attempts[1].operation_id
            local previous = call(a, "move_status", { move_id = rejected })
            local job_id = previous.job_id :: string
            local job = assert(jobs.get_job(job_id))
            test.eq(job.status, "cancelled")
            test.eq(job.execution_seq, 0)
            local wake = assert(jobs.wake_job(job_id, { control = true, ensure_due = true }))
            test.is_false(wake.woken)

            local result = moved(a, request)
            test.is_true(result.move_id ~= rejected)
            test.eq(call(b, "get", { item = { id = result.item } }).item.values.title, "after planning")
            test.eq(call(b, "count", {}).total, 1)
            previous = call(a, "move_status", { move_id = rejected })
            test.eq(previous.status, "failed")
            test.eq(previous.error_code, "head_mismatch")
        end)
        test.it("refuses a source schema that changes after caller admission", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.processes[1].migration = "pin"
            local a, b = fixture.board({ declaration = declaration }), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task", { title = "private" })
            admission.arm(a.id, a.actor:id(), 8)
            local pending = assert(a.executor:async("app:work_call", {
                op = "plan_move", board_id = a.id, request = move_request(b, id, "admission"),
            }))
            steps.wait_for("move schema admission", function(): boolean return admission.arrived(a.id) end)
            steps.call(a, "apply_schema", { declaration = { fields = {
                { code = "title", form = "text", track = true, title = "Changed during admission" },
            } } })
            local _, err = admission.finish(a.id, pending)
            test.not_nil(err)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "access_projection_changed")
            test.eq(call(b, "count", {}).total, 0)
        end)
        test.it("requires source DELETE and target WRITE before either move phase", function()
            local a, b = fixture.board(), fixture.board()
            local id = steps.create(a, "task")
            local member, user = fixture.user(a, "member")
            assert(a.call("grant", { subject_id = user, mask = 3 }))
            assert(b.call("grant", { subject_id = user, mask = 3 }))
            local _, err = member("move", move_request(b, id, "denied"))
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            test.eq(call(b, "count", {}).total, 0)
            assert(a.call("grant", { subject_id = user, mask = 7 }))
            assert(b.call("revoke", { subject_id = user }))
            assert(b.call("grant", { subject_id = user, mask = 1 }))
            local _, target_err = member("move", move_request(b, id, "denied2"))
            test.not_nil(target_err)
            test.eq(target_err:kind(), errors.PERMISSION_DENIED)
        end)
        test.it("keeps source tombstones and resolves old keys through successive moves", function()
            local a, b, c = fixture.board(), fixture.board(), fixture.board()
            grant(a, b); grant(a, c)
            gate(a, true)
            local id = steps.create(a, "task", { title = "traveller" })
            local old = call(a, "get", { item = { id = id } }).item.key
            local first = moved(a, move_request(b, id, "first"))
            test.eq(call(a, "count", {}).total, 0)
            local again = move_request(c, first.item :: string, "second")
            again.board_id = b.id
            local last = moved(a, again)
            local read, err = a.call("get", { item = { key = old } })
            assert(not err and read, steps.detail(err))
            test.eq(read.item.id, last.item)
            test.eq(read.item.values.title, "traveller")
            local ref = { item = { key = old } }
            local agent = assert(a.executor:with_context({ board_id = a.id }):call("kickside.work.traits:get_item", ref))
            test.eq(agent.item.id, last.item)
            local _, foreign = a.call("get", { board_id = b.id, item = ref.item })
            test.eq(foreign:kind(), errors.NOT_FOUND)
            test.eq(foreign:details().code, "item_not_found")
            test.eq(moved(a, move_request(b, id, "first")).item, first.item)
        end)
        test.it("retains an older source alias after an intermediate board's tombstone expires", function()
            local a, b, c = fixture.board(), fixture.board(), fixture.board()
            grant(a, b); grant(a, c)
            gate(a, true)
            local id = steps.create(a, "task")
            local old = call(a, "get", { item = { id = id } }).item.key
            local first = moved(a, move_request(b, id, "hop1"))
            local request = move_request(c, first.item :: string, "hop2")
            request.board_id = b.id
            local last = moved(a, request)
            local tombstone = assert(steps.call(b, "list_changes", {}).items[1])
            test.eq(tombstone.item_id, first.item)
            test.eq(tombstone.op, "delete")
            local instant = clock.deadline(0, time.now():add(366 * 24 * time.HOUR))
            steps.retention_sweep(function(): boolean
                local db = assert(sql.get("app:db"))
                local pending, err = retention.pending_item(db, b.id)
                db:release()
                assert(not err, steps.detail(err))
                return pending == nil
            end)
            local page = steps.retention_prune(b.id, 500, nil, instant)
            test.is_false(page.more)
            test.eq(#steps.call(b, "list_changes", {}).items, 0)
            test.eq(call(a, "get", { item = { key = old } }).item.id, last.item)
        end)
        test.it("coalesces incoming links when old and new move endpoints name the same item", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, false, nil, "move")
            local id = steps.create(a, "task")
            local peer = steps.create(a, "task")
            test.eq(steps.one(a, { op = "link", item = peer, type = "blocks", target = { item = id } }).status, "applied")
            local started = call(a, "move", move_request(b, id, "coalesce"))
            steps.wait_for("target import", function(): boolean return call(b, "count", {}).total == 1 end)
            started=call(a,"move_status",{move_id=started.move_id})
            test.eq(steps.one(a, { op = "link", item = peer, type = "blocks", target = { board = b.id, item = started.item } }).status, "applied")
            gate(a, true)
            steps.wait_for_slot(started.job_id :: string)
            local links = call(a, "list_links", { item = { id = peer } }).links
            test.eq(#links, 1)
            test.eq(links[1].target.board, b.id)
            test.eq(links[1].target.item, started.item)
        end)
        test.it("links and unlinks through the original locator after successive moves", function()
            local a, b, c = fixture.board(), fixture.board(), fixture.board()
            grant(a, b); grant(a, c)
            gate(a, true)
            local from = steps.create(a, "task")
            local old = steps.create(a, "task")
            local first = moved(a, move_request(b, old, "alias-first"))
            local request = move_request(c, first.item :: string, "alias-second")
            request.board_id = b.id
            local last = moved(a, request)
            local target = { item = old }
            test.eq(steps.one(a, { op = "link", item = from, type = "blocks", target = target }).status, "applied")
            local links = call(a, "list_links", { item = { id = from } }).links
            test.eq(#links, 1)
            test.eq(links[1].target.board, c.id)
            test.eq(links[1].target.item, last.item)
            test.eq(steps.one(a, { op = "unlink", item = from, type = "blocks", target = target }).status, "applied")
            test.eq(#call(a, "list_links", { item = { id = from } }).links, 0)
        end)
        test.it("moves a complete subtree and re-resolves internal and external links", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            grant(b, a)
            gate(a, true)
            local root = steps.create(a, "task")
            local child = steps.create(a, "task", { title = "child" }, root)
            local peer = steps.create(a, "task")
            test.eq(steps.one(a, { op = "link", item = root, type = "blocks", target = { item = child } }).status, "applied")
            test.eq(steps.one(a, { op = "link", item = child, type = "relates", target = { item = peer } }).status, "applied")
            local moved = moved(a, move_request(b, root, "subtree"))
            test.eq(#moved.items, 2)
            local links = call(b, "list_links", { item = { id = moved.item } }).links
            test.eq(#links, 1)
            test.eq(links[1].target.board, b.id)
            local target_child = links[1].target.item
            test.eq(call(b, "get", { item = { id = target_child } }).item.parent, moved.item)
            local child_links = call(b, "list_links", { item = { id = target_child } }).links
            local seen = false
            for _, link in ipairs(child_links) do if link.type == "relates" then
                    local other = link.source.board == b.id and link.target or link.source
                    test.eq(other.board, a.id); test.eq(other.item, peer); seen = true
                end end
            test.is_true(seen)
        end)
        test.it("repoints internal item references and preserves cleared and absent cells", function()
            local function declaration(): Map
                local d = fixture.declaration(fixture.fresh_prefix())
                d.fields[#d.fields + 1] = { code = "peer", type = "item", index = "key" }
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "peer"
                return d
            end
            local a, b = fixture.board({ declaration = declaration() }), fixture.board({ declaration = declaration() })
            grant(a, b)
            gate(a, true)
            local root = steps.create(a, "task")
            local child = steps.create(a, "task", { peer = { board = a.id, item = root } }, root)
            test.eq(steps.one(a, { op = "set", item = root, values = { peer = { board = a.id, item = child } }, clear = { "title" } }).status, "applied")
            local result = moved(a, move_request(b, root, "references"))
            local item = call(b, "get", { item = { id = result.item } }).item
            test.eq(item.value_states.title, "cleared")
            test.eq(item.value_states.estimate, "absent")
            test.eq(item.values.peer.board, b.id)
            local other = call(b, "get", { item = { id = item.values.peer.item } }).item
            test.eq(other.parent, result.item)
            test.eq(other.values.peer.board, b.id)
            test.eq(other.values.peer.item, result.item)
        end)
        test.it("recovers phase two without duplicating target imports or accepting source edits", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, false, nil, "move")
            local parent = steps.create(a, "task")
            local new_parent = steps.create(a, "task")
            local id = steps.create(a, "task", { title = "frozen" }, parent)
            local started = call(a, "move", move_request(b, id, "interrupt"))
            steps.wait_for("target phase", function(): boolean return call(b, "count", {}).total == 1 end)
            local before = call(b, "query", {}).items[1]
            local interrupted: Map = {}
            steps.wait_for("retryable phase failure", function(): boolean
                interrupted = call(a, "move_status", { move_id = started.move_id })
                return interrupted.error_code == "move_phase_interrupted"
            end)
            test.eq(interrupted.status, "running")
            local edit = steps.one(a, { op = "set", item = id, values = { title = "late" } })
            test.eq(edit.findings[1].code, "item_move_pending")
            local deletion = steps.one(a, { op = "delete", item = parent })
            test.eq(deletion.findings[1].code, "item_move_pending")
            local reparent = steps.one(a, { op = "parent", item = parent, parent = new_parent })
            test.eq(reparent.findings[1].code, "item_move_pending")
            gate(a, true)
            local status: Map = {}
            steps.wait_for("source finalization", function(): boolean
                status = call(a, "move_status", { move_id = started.move_id })
                return status.status == "done"
            end)
            test.eq(call(b, "count", {}).total, 1)
            test.eq(call(b, "query", {}).items[1].id, before.id)
            test.eq(call(a, "count", {}).total, 2)
        end)
        test.it("does not expose an alias destination to a caller without target READ", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task")
            local old = call(a, "get", { item = { id = id } }).item.key
            moved(a, move_request(b, id, "private"))
            local member, user = fixture.user(a, "member")
            assert(a.call("grant", { subject_id = user, mask = 1 }))
            local _, err = member("get", { item = { key = old } })
            test.not_nil(err)
            test.eq(err:kind(), errors.NOT_FOUND)
        end)
        test.it("declares HTTP routes closed events and exact discovery ids", function()
            local policy = assert(registry.get("kickside.work.security:module_access")).data.policy.resources
            local resources: { [string]: boolean } = {}
            for _, id in ipairs(policy) do resources[id] = true end
            local routes = {}
            for _, endpoint in ipairs(assert(registry.find({ [".kind"] = "http.endpoint" }))) do
                if resources[tostring(endpoint.id)] then routes[endpoint.data.func] = endpoint end
            end
            for _, method in ipairs({ "bulk", "bulk_status", "cancel_bulk", "plan_move", "move", "move_status" }) do
                local endpoint = assert(routes[method], method)
                test.eq(endpoint.data.method, "POST")
                test.eq(endpoint.data.path, "/work/boards/{id}/" .. method)
            end
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task", { estimate = 1 })
            local started, err = a.call("bulk", { key = "contract", query = {},
                ops_template = { { op = "set", values = { estimate = 2 } } } })
            assert(not err and started, steps.detail(err))
            test.eq(finished(a, started.bulk_id).status, "done")
            moved(a, move_request(b, id, "events"))
            local seen: { [string]: boolean } = {}
            for _, h in ipairs({ a, b }) do
                for _, event in ipairs(steps.events(h)) do
                    if event.type == "kickside.work.events:bulk.progress" or event.type == "kickside.work.events:item.move_prepared"
                        or event.type == "kickside.work.events:item.moved_in" or event.type == "kickside.work.events:item.moved_out" then
                        seen[event.type] = true
                        local schema = assert(registry.get(event.type)).data.schema
                        test.eq(schema.additionalProperties, false)
                        test.is_true(json.validate(schema, event.body) == true)
                        test.is_nil(event.body.identity)
                        test.is_nil(event.body.actor_context)
                    end
                end
            end
            for _, name in ipairs({ "bulk.progress", "item.move_prepared", "item.moved_in", "item.moved_out" }) do
                local event_id = "kickside.work.events:" .. name
                test.is_true(seen[event_id])
                test.is_true(resources[event_id])
                test.is_true(resources["kickside.work.events:" .. name:gsub("%.", "_") .. "_port"])
            end
        end)
        test.it("expires aliases with source tombstones at the declared retention window", function()
            local a, b = fixture.board(), fixture.board()
            grant(a, b)
            gate(a, true)
            local id = steps.create(a, "task")
            local key = call(a, "get", { item = { id = id } }).item.key
            local destination = moved(a, move_request(b, id, "retained"))
            test.eq(call(a, "get", { item = { key = key } }).item.id, destination.item)
            local tombstone = assert(steps.call(a, "list_changes", {}).items[1])
            test.eq(tombstone.item_id, id)
            test.eq(tombstone.op, "delete")
            local instant = clock.deadline(0, time.now():add(366 * 24 * time.HOUR))
            steps.retention_sweep(function(): boolean
                local db = assert(sql.get("app:db"))
                local pending, err = retention.pending_item(db, a.id)
                db:release()
                assert(not err, steps.detail(err))
                return pending == nil
            end)
            local page = steps.retention_prune(a.id, 500, nil, instant)
            test.is_false(page.more)
            test.eq(#steps.call(a, "list_changes", {}).items, 0)
            local _, err = a.call("get", { item = { key = key } })
            test.not_nil(err)
            test.eq(err:kind(), errors.NOT_FOUND)
        end)
        test.it("refuses a type's subtree policy and invalid mappings before target creation", function()
            local decl = fixture.declaration(fixture.fresh_prefix())
            decl.item_types[3].move_children = "refuse"
            local a, b = fixture.board({ declaration = decl }), fixture.board()
            grant(a, b)
            gate(a, true)
            local root = steps.create(a, "task")
            steps.create(a, "task", nil, root)
            local plan = call(a, "plan_move", move_request(b, root, "refuse"))
            test.is_false(plan.allowed)
            test.eq(plan.findings[1].code, "move_children_refused")
            local id = steps.create(a, "task")
            local request = move_request(b, id, "bad")
            request.map = { type = { task = "missing" } }
            local bad = call(a, "plan_move", request)
            test.is_false(bad.allowed)
            test.eq(bad.findings[1].code, "move_type_unknown")
            test.eq(call(b, "count", {}).total, 0)
        end)
    end)
end
return { run = test.run_cases(define) }
