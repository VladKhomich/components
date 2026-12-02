-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local scoped = require("scoped")
local test = require("test")
local time = require("time")
local steps = require("steps")
local fixture = require("fixture")
local json = require("json")

local PLUGIN = "kickside.work.time:plugin"
local EVENTS = "kickside.work.time.events:"

type Row = { [string]: unknown }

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
            test.eq(projection.input_mode, "prefetch_events")
            local worker_id = assert((projection.worker_ref :: string):match("^func://(.+)$"))
            local worker = assert(registry.get(worker_id))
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

        test.it("writes to an enrolled ledger without converging its declaration again", function()
            local _, board = activate()
            local item = steps.create(board, "task")
            log(board, item, "first")

            local binding = "kickside.core:threads_binding"
            local original = assert(registry.get(binding))
            local replacement = assert(registry.get(binding))
            replacement.data.contracts[1].methods.ensure_thread = "app:refuse_repeated_time_thread_ensure"
            local changes = assert(registry.snapshot()):changes()
            changes:update(replacement)
            assert(changes:apply())
            local created, err = board.call("time.create", {
                item = item, key = "second", minutes = 30, work_date = time.now():utc():format("2006-01-02"),
            })
            changes = assert(registry.snapshot()):changes()
            changes:update(original)
            assert(changes:apply())

            assert(created, steps.detail(err))
            local totals = steps.call(board, "time.totals", { item = item })
            test.eq(totals.entry_count, 2)
            test.eq(totals.direct_minutes, 60)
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

        test.it("folds committed changes through Threads and does not apply a replay twice", function()
            local admin, board, attachment = activate()
            local item = steps.create(board, "task", { time_original_minutes = 60 })
            local today = time.now():utc()
            local day = today:format("2006-01-02")
            local yesterday = today:add(-24 * time.HOUR):format("2006-01-02")
            local request = { item = item, key = "replay", minutes = 30, note = "original", work_date = day }
            local first = steps.call(board, "time.create", request)
            log(board, item, "peer")
            local replay = steps.call(board, "time.create", request)
            test.is_true(replay.replayed)
            test.eq(replay.id, first.id)
            test.eq(steps.call(board, "time.totals", { item = item }).direct_minutes, 60)

            steps.call(board, "time.edit", { id = first.id, expected_version = first.version,
                minutes = 45, work_date = yesterday, note = "corrected" })
            local listing = steps.call(board, "time.list", { item = item, sort = "newest" })
            local edited = listing.entries[2]
            test.eq(edited.id, first.id)
            test.eq(edited.version, 2)
            test.eq(edited.work_date, yesterday)
            test.eq(edited.note, "corrected")
            test.eq(steps.call(board, "time.totals", { item = item }).direct_minutes, 75)
            test.is_true(steps.call(board, "time.totals", { item = item }).over_estimate)

            steps.call(board, "time.delete", { id = first.id, expected_version = edited.version })
            local attached: fixture.Handle = {
                id = attachment, prefix = board.prefix,
                call = function(op, value) return admin.call(op, value, attachment) end,
            }
            local page = steps.call(attached, "events", {}).events
            test.eq(page[#page - 1].type, EVENTS .. "worklog.deleted")
            test.eq(steps.catch_up(attached, "kickside.work.time:worklogs", page[#page].seq).ticks, 0)
            local total = steps.call(board, "time.totals", { item = item })
            test.eq(total.entry_count, 1)
            test.eq(total.direct_minutes, 30)
            test.is_false(total.over_estimate)
            local prior_day = steps.call(board, "time.totals", { from = yesterday, to = yesterday })
            test.eq(prior_day.groups[1].entry_count, 0)
        end)

        test.it("refuses a write while its projection is paused and applies it once after resume", function()
            local admin, board, attachment = activate()
            local item = steps.create(board, "task")
            log(board, item, "existing")
            local cursor = { thread_id = attachment, kind = "kickside.work.time:worklogs" }
            local paused, pause_err = admin.call("pause_projection", cursor)
            assert(paused, steps.detail(pause_err))
            local before = assert(admin.call("events", {}, attachment)).events
            local request = { item = item, key = "paused", minutes = 40,
                work_date = time.now():utc():format("2006-01-02") }
            local result, failure = board.call("time.create", request)
            test.is_nil(result)
            test.eq(assert(failure):kind(), errors.CONFLICT)
            test.eq(#assert(admin.call("events", {}, attachment)).events, #before)
            test.eq(steps.call(board, "time.totals", { item = item }).direct_minutes, 30)
            local resumed, resume_err = admin.call("resume_projection", cursor)
            assert(resumed, steps.detail(resume_err))
            test.is_false(steps.call(board, "time.create", request).replayed)
            test.is_true(steps.call(board, "time.create", request).replayed)
            test.eq(steps.call(board, "time.totals", { item = item }).direct_minutes, 70)
        end)

        test.it("refuses a worklog replay after its item moves to another board", function()
            local admin, board, attachment = activate()
            local item = steps.create(board, "task")
            local request = { item = item, key = "moved", minutes = 30,
                work_date = time.now():utc():format("2006-01-02") }
            steps.call(board, "time.create", request)
            local before = assert(admin.call("events", {}, attachment)).events
            local move = steps.call(board, "move", {
                item = item, to_board = scoped.board(admin).id, key = "retire",
                map = { type = {}, state = {}, fields = {}, relations = {} },
            })
            steps.moved(board, move)
            local result, err = board.call("time.create", request)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.NOT_FOUND)
            test.eq(#assert(admin.call("events", {}, attachment)).events, #before)
            local day = request.work_date
            test.eq(#steps.call(board, "time.list", { from = day, to = day }).entries, 0)
        end)
    end)
end

return { run = test.run_cases(define) }
