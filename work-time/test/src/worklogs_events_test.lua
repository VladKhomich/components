-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local funcs = require("funcs")
local registry = require("registry")
local scoped = require("scoped")
local security = require("security")
local sql = require("sql")
local test = require("test")
local time = require("time")
local uuid = require("uuid")

local PLUGIN = "kickside.work.time:plugin"
local EVENTS = "kickside.work.time.events:"
local WORKER = "kickside.work.time.persist:worklog_fold"

type Row = { [string]: unknown }
type Event = { seq: integer, type: string, body: Row }

local function fixture(): (string, string)
    local attachment, board = uuid.v4(), uuid.v4()
    local db = assert(sql.get("app:db"))
    local _, err = db:execute("INSERT INTO kickside_work_time_attachment (attachment_id, board_id) VALUES ($1,$2)",
        { attachment, board })
    assert(db:release())
    assert(not err, tostring(err))
    return attachment, board
end

local function rows(statement: string, attachment: string): { Row }
    local db = assert(sql.get("app:db"))
    local result, err = db:query(statement, { attachment })
    assert(db:release())
    return assert(result :: { Row }?, tostring(err))
end

local function execute(statement: string, attachment: string)
    local db = assert(sql.get("app:db"))
    local _, err = db:execute(statement, { attachment })
    assert(db:release())
    assert(not err, tostring(err))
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

local function created(seq: integer, id: string, minutes: integer): Event
    return event(seq, "worklog.created", { entry_id = id, item_id = "item", person_id = "author", minutes = minutes,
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
            local attachment = fixture()
            local kind = assert(registry.get("kickside.work.time:attachment_manifest")).meta.attachment :: string
            local actor = security.new_actor("system:work_time_projection_fixture", {})
            local publisher = assert(security.policy("app:work_time_fact_fixture"))
            local definition = assert(contract.get("kickside.core:threads"))
            local threads = assert(definition:with_actor(actor):with_scope(security.scope():with(publisher)):open())
            local provisioned, provision_err = threads:create({ id = attachment, impl_id = kind })
            assert(provisioned, tostring(provision_err))
            test.eq(provisioned.thread_id, attachment)
            local fact = created(1, "from-thread", 30)
            local emitted, emit_err = threads:emit({ component_id = attachment, type = fact.type, body = fact.body })
            assert(emitted, tostring(emit_err))
            local caught, catch_err = threads:catch_up_projection({ thread_id = attachment, kind = "kickside.work.time:worklogs",
                target_seq = emitted.max_seq, deadline = time.now():add(10 * time.SECOND):format(time.RFC3339) })
            assert(caught, tostring(catch_err))
            test.eq(caught.done, true)
            local log = rows("SELECT entry_id, last_seq FROM kickside_work_time_worklog WHERE attachment_id = $1", attachment)[1]
            test.eq(log.entry_id, "from-thread")
            test.eq(log.last_seq, emitted.max_seq)
            local policy = rows("SELECT event_hot_retention_days FROM kickside_retention_policy WHERE thread_id = $1", attachment)[1]
            test.eq(policy.event_hot_retention_days, 400)
        end)

        test.it("keeps the projection foldable when concurrent creates share an item total", function()
            local attachment = fixture()
            local kind = assert(registry.get("kickside.work.time:attachment_manifest")).meta.attachment :: string
            local actor = security.new_actor("system:work_time_projection_fixture", {})
            local publisher = assert(security.policy("app:work_time_fact_fixture"))
            local definition = assert(contract.get("kickside.core:threads"))
            local threads = assert(definition:with_actor(actor):with_scope(security.scope():with(publisher)):open())
            local provisioned, provision_err = threads:create({ id = attachment, impl_id = kind })
            assert(provisioned, tostring(provision_err))

            -- Both writers validate against the empty item ledger.
            test.eq(#rows("SELECT minutes FROM kickside_work_time_total WHERE attachment_id = $1", attachment), 0)
            local function append(fact: Event, version: integer): (any?, error?)
                local subject = "item/" .. (fact.body.item_id :: string)
                return threads:append_events({ thread_id = attachment, expect = { subject = subject, version = version },
                    events = { { type = fact.type, role = "system", body = fact.body, subject = subject,
                        external = { external_source = "kickside.work.time", external_id = fact.body.entry_id } } } })
            end
            local first = created(1, "first", 40)
            local committed, append_err = append(first, 0)
            assert(committed, tostring(append_err))
            local second = created(2, "second", 40)
            local competing, conflict = append(second, 0)
            test.is_nil(competing)
            test.eq(assert(conflict):kind(), errors.CONFLICT)
            test.eq(conflict:details().reason, "version_mismatch")
            local unrelated = created(2, "other", 40)
            unrelated.body.item_id = "other-item"
            local independent, independent_err = append(unrelated, 0)
            assert(independent, tostring(independent_err))
            apply(attachment, 1, 2, { first, unrelated })
            test.eq(#rows("SELECT minutes FROM kickside_work_time_total WHERE attachment_id = $1", attachment), 2)

        end)

        test.it("replays create, edit and delete using only facts and Time rows", function()
            local attachment, board = fixture()
            execute([[INSERT INTO kickside_work_time_item (attachment_id, item_id, original_minutes)
                VALUES ($1, 'item', 60)]], attachment)
            local initial = { created(1, "first", 30), created(2, "second", 20), event(3, "worklog.changed", {}) }
            local edit = event(4, "worklog.edited", { entry_id = "first", version = 2, minutes = 45, work_date = "2099-01-02" })
            local delete = event(5, "worklog.deleted", { entry_id = "first", version = 3 })
            local function log(): Row?
                return rows([[SELECT * FROM kickside_work_time_worklog WHERE attachment_id = $1 AND entry_id = 'first']], attachment)[1]
            end
            local function total(minutes: integer, count: integer, over: integer)
                local row = rows("SELECT * FROM kickside_work_time_total WHERE attachment_id = $1", attachment)[1]
                test.eq(row.board_id, board)
                test.eq(row.minutes, minutes)
                test.eq(row.entry_count, count)
                test.eq(row.over_estimate, over)
            end
            local function daily(): { Row }
                return rows("SELECT * FROM kickside_work_time_daily WHERE attachment_id = $1 ORDER BY work_date", attachment)
            end

            apply(attachment, 1, 3, initial)
            apply(attachment, 1, 3, initial)
            local first = assert(log())
            test.eq(first.person_id, "author")
            test.eq(first.request_hash, "digest")
            test.eq(first.created_on, "2099-01-01")
            test.eq(first.last_seq, 1)
            test.eq(first.version, 1)
            total(50, 2, 0)
            test.eq(daily()[1].minutes, 50)

            apply(attachment, 3, 4, { initial[3], edit })
            apply(attachment, 4, 4, { edit })
            local edited = assert(log())
            test.eq(edited.version, 2)
            test.eq(edited.last_seq, 4)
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

            apply(attachment, 5, 5, { delete })
            apply(attachment, 1, 5, { initial[1], initial[2], initial[3], edit, delete })
            test.is_nil(log())
            total(20, 1, 0)
            test.eq(#daily(), 1)
            test.eq(rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment)[1].seq, 5)
            test.eq(#rows("SELECT entry_id FROM kickside_work_time_receipt WHERE attachment_id = $1", attachment), 0)
        end)

        test.it("rolls back all state and its mark when a batch cannot be applied", function()
            local attachment = fixture()
            local _, err = fold(attachment, 1, 2, { created(1, "valid", 30), created(2, "overflow", math.maxinteger) })
            assert(err, "expected the overflowing batch to fail")
            test.eq(err:kind(), errors.INVALID)
            for _, statement in ipairs({
                "SELECT entry_id FROM kickside_work_time_worklog WHERE attachment_id = $1",
                "SELECT item_id FROM kickside_work_time_item WHERE attachment_id = $1",
                "SELECT item_id FROM kickside_work_time_daily WHERE attachment_id = $1",
                "SELECT item_id FROM kickside_work_time_total WHERE attachment_id = $1",
                "SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1",
            }) do
                test.eq(#rows(statement, attachment), 0)
            end
            apply(attachment, 1, 1, { created(1, "valid", 30) })
        end)

        test.it("does not restore worklogs for retired items or attachments", function()
            local attachment = fixture()
            execute([[INSERT INTO kickside_work_time_item (attachment_id, item_id, retired_at_ms)
                VALUES ($1, 'item', 1)]], attachment)
            apply(attachment, 1, 1, { created(1, "first", 30) })
            test.eq(rows("SELECT seq FROM kickside_work_time_mark WHERE attachment_id = $1", attachment)[1].seq, 1)

            execute("UPDATE kickside_work_time_attachment SET retired_at_ms = 1 WHERE attachment_id = $1", attachment)
            local other = created(2, "second", 40)
            other.body.item_id = "other"
            apply(attachment, 2, 2, { other })
            test.eq(#rows("SELECT entry_id FROM kickside_work_time_worklog WHERE attachment_id = $1", attachment), 0)
            test.eq(#rows("SELECT item_id FROM kickside_work_time_item WHERE attachment_id = $1 AND item_id = 'other'", attachment), 0)
        end)
    end)
end

return { run = test.run_cases(define) }
