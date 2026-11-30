-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local registry = require("registry")
local scoped = require("scoped")
local sql = require("sql")
local test = require("test")
local time = require("time")
local steps = require("steps")
local fixture = require("fixture")
local json = require("json")
local storage = require("storage")
local retention = require("retention")

local PLUGIN = "kickside.work.time:plugin"
local EVENTS = "kickside.work.time.events:"
local WORKER = "kickside.work.time.persist:worklog_fold"

type Row = { [string]: unknown }
type Event = { seq: integer, type: string, body: Row }

local function activate(): (scoped.Session, fixture.Handle, string)
    local admin = scoped.admin()
    local board = scoped.board(admin)
    steps.call(board, "apply_schema", {
        declaration = { plugins = { { use = PLUGIN } } },
        plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
    })
    local attachment: string?
    steps.wait_for(board.id, "Time attachment readiness", function()
        local context = steps.call(board, "plugin_context", { plugin = PLUGIN })
        if context.lifecycle.state == "ready" then attachment = context.attachment_id end
        return attachment ~= nil
    end)
    return admin, board, assert(attachment)
end

local function log(board: fixture.Handle, item: string, key: string): Row
    return steps.call(board, "time.create", {
        item = item, key = key, minutes = 30, work_date = time.now():utc():format("2006-01-02"),
    })
end

local function rows(statement: string, attachment: string): { Row }
    local db = assert(sql.get("app:db"))
    local result, err = db:query(statement, { attachment })
    assert(db:release())
    return assert(result :: { Row }?, tostring(err))
end

local function item_fence(board: fixture.Handle, attachment: string, estimate: integer?): (string, integer)
    local item = steps.create(board, "task", { time_original_minutes = estimate })
    local entry = log(board, item, "fixture")
    steps.call(board, "time.delete", { id = entry.id, expected_version = entry.version })
    local mark = rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment)[1]
    return item, mark.seq :: integer
end

local function fold(attachment: string, first: integer, last: integer, events: { Event }): (Row?, error?)
    local result, err = funcs.call(WORKER, {
        thread_id = attachment, events = events,
        range = { from_seq = first, to_seq = last, target_seq = last, processed_count = #events },
    })
    return result :: Row?, err
end

local function event(seq: integer, name: string, body: Row): Event
    return { seq = seq, type = EVENTS .. name, body = body }
end

local function created(seq: integer, item: string, id: string, minutes: integer): Event
    return event(seq, "worklog.created", { entry_id = id, item_id = item, person_id = "author", minutes = minutes,
        work_date = "2099-01-01", sprint_id = "sprint", note = "original", request_hash = "digest", created_on = "2099-01-01" })
end

local function apply(attachment: string, first: integer, last: integer, events: { Event })
    local result, err = fold(attachment, first, last, events)
    assert(result, tostring(err))
    test.eq(result.last_seq, last)
end

local function define()
    test.describe("Work Time worklog events", function()
        test.it("declares system-only signals and facts and a private attachment fold", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            local route = "/" .. board.id
            local activated = admin.http("POST", route .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
            })
            test.eq(activated.status, 200, activated.raw)
            local schema = admin.http("POST", route .. "/get_schema", {})
            test.eq(schema.status, 200, schema.raw)
            local active = schema.body.data.plugins[1]
            test.eq(active.plugin, PLUGIN)
            test.is_true(active.active)
            test.not_nil(active.attachment_id)

            local manifest = assert(registry.get("kickside.work.time:attachment_manifest"))
            local binding = assert(registry.get(manifest.meta.attachment :: string))
            test.eq(binding.kind, "contract.binding")
            local events = binding.meta.events
            test.not_nil(events, "the activated Time attachment binding must declare its event policy")
            test.eq(events.read, "admin")
            local system_only: { [string]: boolean } = {}
            for _, output in ipairs(events.output) do
                local id = output.type :: string
                local name = assert(id:match(":([^:]+)$"))
                system_only[name] = output.system_only == true
            end
            test.eq(system_only["worklog.changed"], true)
            test.eq(system_only["time.over_estimate"], true)
            for _, name in ipairs({ "worklog.created", "worklog.edited", "worklog.deleted" }) do
                test.eq(system_only[name], true)
                local fact = assert(registry.get(EVENTS .. name))
                test.eq(fact.meta.type, "kickside.core.threads.event")
                test.eq(fact.meta.output_kind, manifest.meta.attachment)
                test.eq(fact.data.schema.additionalProperties, false)
            end
            test.eq(binding.meta.retention.event_days, 400)
            local projection = binding.meta.projections[1]
            test.eq(projection.kind, "kickside.work.time:worklogs")
            test.eq(projection.worker_ref, "func://" .. WORKER)
            test.eq(projection.input_mode, "prefetch_events")
            local worker = assert(registry.get(WORKER))
            test.eq(worker.meta.type, "projection.worker")
            test.eq(worker.meta.private, true)
            test.eq(worker.meta.component_owned, true)
            for name, field in pairs({
                worklog_changed_port = "worklog.changed", over_estimate_port = "time.over_estimate",
            }) do
                local port = assert(registry.get(EVENTS .. name))
                test.eq(port.meta.type, "kickside.automation.port")
                test.eq(port.data.binding, manifest.meta.attachment)
                test.eq(port.data.event, EVENTS .. field)
            end
        end)

        test.it("folds a fact when Core provisions the attachment thread", function()
            local admin, board, attachment = activate()
            local item = steps.create(board, "task")
            local entry = log(board, item, "from-thread")
            local listing = steps.call(board, "time.list", { item = item })
            test.eq(listing.entries[1].id, entry.id)
            local events, err = admin.call("events", {}, attachment)
            assert(events, steps.detail(err))
            local fact = events.events[1]
            test.eq(fact.type, EVENTS .. "worklog.created")
            test.eq(assert(json.decode(fact.body)).entry_id, entry.id)
            local policy = admin.http("GET", "/api/threads/" .. attachment .. "/retention")
            test.eq(policy.status, 200, policy.raw)
            test.eq(policy.body.policy.event_hot_retention_days, 400)
        end)

        test.it("keeps independent item ledgers foldable when creates run concurrently", function()
            local admin, board = activate()
            local one, two = steps.create(board, "task"), steps.create(board, "task")
            local futures = {}
            for i, item in ipairs({ one, two }) do
                futures[i] = assert(admin.executor:async("app:work_call", { op = "time.create", board_id = board.id,
                    request = { item = item, key = "concurrent-" .. i, minutes = 40,
                        work_date = time.now():utc():format("2006-01-02") } }))
            end
            for _, future in ipairs(futures) do
                future:response():receive()
                local reply, err = future:result()
                assert(reply and reply:data(), steps.detail(err))
            end
            log(board, one, "same-ledger")
            local first = steps.call(board, "time.list", { item = one })
            local second = steps.call(board, "time.list", { item = two })
            test.eq(#first.entries, 2)
            test.eq(first.entries[1].minutes + first.entries[2].minutes, 70)
            test.eq(#second.entries, 1)
            test.eq(second.entries[1].minutes, 40)
        end)

        test.it("replays create, edit and delete using only facts and Time rows", function()
            local _, board, attachment = activate()
            local item, mark = item_fence(board, attachment, 60)
            local initial = { created(mark + 1, item, "first", 30), created(mark + 2, item, "second", 20),
                event(mark + 3, "worklog.changed", {}) }
            local edit = event(mark + 4, "worklog.edited", { entry_id = "first", version = 2, minutes = 45, work_date = "2099-01-02" })
            local delete = event(mark + 5, "worklog.deleted", { entry_id = "first", version = 3 })
            local function log(): Row?
                return rows([[SELECT * FROM kickside_work_time_worklog WHERE attachment_id = $1 AND entry_id = 'first']], attachment)[1]
            end
            local function total(minutes: integer, count: integer, over: integer)
                local row = rows("SELECT * FROM kickside_work_time_total WHERE attachment_id = $1", attachment)[1]
                test.eq(row.board_id, board.id)
                test.eq(row.minutes, minutes)
                test.eq(row.entry_count, count)
                test.eq(row.over_estimate, over)
            end
            local function daily(): { Row }
                return rows("SELECT * FROM kickside_work_time_daily WHERE attachment_id = $1 ORDER BY work_date", attachment)
            end

            apply(attachment, mark + 1, mark + 3, initial)
            apply(attachment, mark + 1, mark + 3, initial)
            local first = assert(log())
            test.eq(first.person_id, "author")
            test.eq(first.request_hash, "digest")
            test.eq(first.created_on, "2099-01-01")
            test.eq(first.last_seq, mark + 1)
            test.eq(first.version, 1)
            total(50, 2, 0)
            test.eq(daily()[1].minutes, 50)

            apply(attachment, mark + 3, mark + 4, { initial[3], edit })
            apply(attachment, mark + 4, mark + 4, { edit })
            local edited = assert(log())
            test.eq(edited.version, 2)
            test.eq(edited.last_seq, mark + 4)
            test.eq(edited.request_hash, "digest")
            test.is_nil(edited.note)
            test.is_nil(edited.sprint_id)
            total(65, 2, 1)
            local buckets = daily()
            test.eq(#buckets, 2)
            test.eq(buckets[1].minutes, 20)
            test.eq(buckets[1].entry_count, 1)
            test.eq(buckets[2].work_date, "2099-01-02")
            test.eq(buckets[2].sprint_id, "")
            test.eq(buckets[2].minutes, 45)

            apply(attachment, mark + 5, mark + 5, { delete })
            apply(attachment, mark + 1, mark + 5, { initial[1], initial[2], initial[3], edit, delete })
            test.is_nil(log())
            total(20, 1, 0)
            test.eq(#daily(), 1)
            test.eq(rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment)[1].seq, mark + 5)
        end)

        test.it("rolls back all state and its mark when a batch cannot be applied", function()
            local _, board, attachment = activate()
            local item, mark = item_fence(board, attachment)
            local _, err = fold(attachment, mark + 1, mark + 2, {
                created(mark + 1, item, "valid", 30), created(mark + 2, item, "overflow", math.maxinteger),
            })
            assert(err, "expected the overflowing batch to fail")
            test.eq(err:kind(), errors.INVALID)
            for _, statement in ipairs({
                "SELECT entry_id FROM kickside_work_time_worklog WHERE attachment_id = $1",
                "SELECT item_id FROM kickside_work_time_daily WHERE attachment_id = $1",
                "SELECT item_id FROM kickside_work_time_total WHERE attachment_id = $1",
            }) do
                test.eq(#rows(statement, attachment), 0)
            end
            test.eq(rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment)[1].seq, mark)
            apply(attachment, mark + 1, mark + 1, { created(mark + 1, item, "valid", 30) })
        end)

        test.it("does not recreate Time rows when a fact reaches a drained scope", function()
            local admin, board, attachment = activate()
            local item = steps.create(board, "task")
            log(board, item, "moved")
            local events, err = admin.call("events", {}, attachment)
            assert(events, steps.detail(err))
            local fact = events.events[1]
            local move = steps.call(board, "move", {
                item = item, to_board = scoped.board(admin).id, key = "retire",
                map = { type = {}, state = {}, fields = {}, relations = {} },
            })
            steps.wait_for(board.id, "move to finish", function()
                local status = steps.call(board, "move_status", { move_id = move.move_id })
                assert(status.status ~= "failed", json.encode(status))
                return status.status == "done"
            end)
            steps.call(board, "catch_up_projection", {
                thread_id = board.id, kind = "kickside.work.time:items", projection_key = "kickside.work.plugin:" .. PLUGIN,
                target_seq = steps.call(board, "query", {}).as_of, max_ticks = 1000,
            })

            local function sweep()
                local result = assert(storage.with_db(function(db) return retention.sweep(db, time.now()), nil end))
                assert(result.success, steps.detail(result.error))
            end
            sweep()
            local next_seq = (events.events[#events.events].seq :: integer) + 1
            local delayed = event(next_seq, "worklog.created", assert(json.decode(fact.body)) :: Row)
            apply(attachment, next_seq, next_seq, { delayed })
            test.eq(#rows("SELECT entry_id FROM kickside_work_time_worklog WHERE attachment_id = $1", attachment), 0)
            test.eq(#rows("SELECT item_id FROM kickside_work_time_item WHERE attachment_id = $1", attachment), 0)

            steps.call(board, "apply_schema", { declaration = { plugins = {} } })
            steps.deleted(attachment)
            sweep()
            apply(attachment, next_seq, next_seq, { delayed })
            test.eq(#rows("SELECT entry_id FROM kickside_work_time_worklog WHERE attachment_id = $1", attachment), 0)
            test.eq(#rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment), 0)
        end)
    end)
end

return { run = test.run_cases(define) }
