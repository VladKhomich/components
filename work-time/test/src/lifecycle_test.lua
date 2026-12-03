-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local scoped = require("scoped")
local steps = require("steps")
local fixture = require("fixture")
local test = require("test")
local time = require("time")
local json = require("json")
local registry = require("registry")
local store = require("store")
local storage = require("storage")
local attachment_repo = require("attachment_repo")
local item_repo = require("item_repo")
local worklog_repo = require("worklog_repo")
local retention = require("retention")

type Map = { [string]: any }
local PLUGIN = "kickside.work.time:plugin"
local PROJECTION = "kickside.work.time:items"
local ORIGINAL = "time_original_minutes"
local SCOPE = "kickside.work.time:logged_time"

local function date(offset: integer): string
    return time.now():utc():add(offset * 24 * time.HOUR):format("2006-01-02")
end

local function activate(board: fixture.Handle, rounding: integer?): string
    steps.call(board, "apply_schema", {
        declaration = { plugins = { { use = PLUGIN } } },
        plugin_configs = { [PLUGIN] = { item_types = { "task" }, rounding_minutes = rounding or 1 } },
    })
    local attachment: string?
    steps.wait_for(board.id, "Time attachment readiness", function()
        local schema = steps.call(board, "get_schema", {})
        for _, plugin in ipairs(schema.plugins) do
            if plugin.plugin == PLUGIN and plugin.lifecycle.state == "ready" then
                test.not_nil(plugin.projections[PROJECTION], "Time must register its state projection")
                attachment = plugin.attachment_id
            end
        end
        return attachment ~= nil
    end)
    return assert(attachment)
end

local function setup(admin: scoped.Session, holder: scoped.Session?, purge_trash: boolean?): (fixture.Handle, string)
    local declaration = fixture.declaration(fixture.fresh_prefix()) :: Map
    if purge_trash then declaration.policy = { trash_days = 0 } end
    if holder then
        declaration.fields[#declaration.fields + 1] = { code = "level", form = "text", index = "key" }
        declaration.item_types[3].fields[#declaration.item_types[3].fields + 1] = "level"
        declaration.visibility = { field = "level", levels = {
            { id = "private", holders = { { user = holder.id } } },
        } }
    end
    local board = scoped.board(admin, declaration)
    local attachment = activate(board)
    if holder then
        assert(board.call("grant", { subject_id = holder.id, mask = 3 }))
        assert(admin.call("grant", { subject_id = holder.id, mask = 3 }, attachment))
    end
    return board, attachment
end

local function mutation(actor: scoped.Session, board: fixture.Handle, method: string, args: Map): (Map?, error?)
    local out, err = actor.call("time." .. method, args, board.id)
    return out :: Map?, err
end

local function log(actor: scoped.Session, board: fixture.Handle, item: string, key: string, minutes: integer?, offset: integer?): Map
    local out, err = mutation(actor, board, "create", {
        item = item, key = key, minutes = minutes or 80, work_date = date(offset or 0),
    })
    assert(out and not err, steps.detail(err))
    return out
end

local function caught_up(board: fixture.Handle, min_seq: integer): integer
    local result = steps.catch_up(board, PROJECTION, min_seq)
    test.is_true(result.done)
    local state = steps.call(board, "plugin_context", { plugin = PLUGIN }).projections[PROJECTION]
    assert(state and not state.parked, tostring(state and state.error))
    test.is_true(state.last_seq >= min_seq and not state.bootstrapping)
    return result.ticks :: integer
end

local function estimate_events(admin: scoped.Session, attachment: string): { Map }
    local result, err = admin.call("events", { event_type = "kickside.work.time.events:time.over_estimate" }, attachment)
    return assert(result, steps.detail(err)).events
end

local function over_at(actor: scoped.Session, board: fixture.Handle, seq: integer): { Map }
    caught_up(board, seq)
    local result, err = actor.call("query", { min_seq = seq,
        scopes = { { id = SCOPE, where = { over_estimate = { eq = 1 } } } } }, board.id)
    assert(result and not err, steps.detail(err))
    return result.items
end

local function retained(attachment: string, item: string?): integer
    local rows, err = storage.with_db(function(db) return worklog_repo.page_scope(db, attachment, item, 100) end)
    return #assert(rows, steps.detail(err))
end

local function purge(board: fixture.Handle, item: string)
    steps.wait_for_change(board.id, "the installed Work sweeper to purge trash", function()
        test.eq(steps.one(board, { op = "delete", item = item }).status, "applied")
    end, function(): boolean
        local page = steps.call(board, "events", { event_type = "kickside.work.events:item.purged" })
        for _, event in ipairs(page.events) do
            if assert(json.decode(event.body)).item == item then
                local caught = steps.catch_up(board, "kickside.work:board_model", event.seq)
                test.is_true(caught.done)
                return true
            end
        end
        return false
    end)
end

local function sweep(now: time.Time): retention.Result
    local result, err = storage.with_db(function(db) return retention.sweep(db, now), nil end)
    assert(result and not err, steps.detail(err))
    assert(result.success, steps.detail(result.error))
    return result
end

local function estimate(board: fixture.Handle, item: string, minutes: integer): integer
    local change = steps.one(board, { op = "set", item = item, values = { [ORIGINAL] = minutes } })
    test.eq(change.status, "applied")
    return (assert(steps.get(board, item))).as_of :: integer
end

local function define()
    test.describe("Work Time projection and retention", function()
        test.it("recognizes a Time projection target committed before the wait", function()
            local board = setup(scoped.admin())
            steps.create(board, "task")
            local target = steps.call(board, "get_schema", {}).as_of
            local committed = steps.catch_up(board, PROJECTION, target)
            test.is_true(committed.done)
            test.eq(caught_up(board, target), 0)
        end)
        test.it("reads an already-ready Time attachment without a job notice", function()
            local board, attachment = setup(scoped.admin())
            local reads = 0
            steps.wait_for(board.id, "the committed Time attachment", function()
                reads = reads + 1
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).attachment_id == attachment
            end)
            test.eq(reads, 1)
        end)

        test.it("groups and counts only items with logged time through the declared scope", function()
            local admin = scoped.admin()
            local board = setup(admin)
            local logged = steps.create(board, "task")
            steps.create(board, "task")
            log(admin, board, logged, "scope-page", 15)
            local scope: string?
            for _, choice in ipairs(steps.call(board, "schema_options", {}).scopes) do
                if choice.id == SCOPE then scope = choice.id end
            end
            local filtered = steps.call(board, "query", {
                scopes = { { id = assert(scope), where = { minutes = { gt = 0 } } } },
                group_by = "state", limit = 1,
            })
            test.eq(#filtered.items, 1)
            test.eq(filtered.items[1].id, logged)
            test.eq(filtered.groups[1].count, 1)
        end)
        test.it("signals observed estimate transitions and coalesces a crossing reversed in one apply", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin)
            local item = steps.create(board, "task", { [ORIGINAL] = 100 })
            log(admin, board, item, "crossing")
            local seq = (assert(steps.get(board, item))).as_of
            test.eq(#over_at(admin, board, seq), 0)
            local result = assert(steps.apply(board, {
                { op = "set", item = item, values = { [ORIGINAL] = 50 } },
                { op = "set", item = item, values = { [ORIGINAL] = 100 } },
            }))
            for _, outcome in ipairs(result.outcomes) do test.eq(outcome.status, "applied") end
            seq = (assert(steps.get(board, item))).as_of
            test.eq(#over_at(admin, board, seq), 0)
            test.eq(#estimate_events(admin, attachment), 0)
            test.eq(over_at(admin, board, estimate(board, item, 50))[1].id, item)
            test.eq(#estimate_events(admin, attachment), 1)
            test.eq(#over_at(admin, board, estimate(board, item, 60)), 1)
            test.eq(#estimate_events(admin, attachment), 1)
            test.eq(#over_at(admin, board, estimate(board, item, 100)), 0)
            local events = estimate_events(admin, attachment)
            test.eq(#events, 2)
            test.is_true(events[1].external_id ~= events[2].external_id)
            for _, event in ipairs(events) do
                local body = assert(json.decode(event.body)) :: Map
                test.eq(body.board_id, board.id)
                test.eq(body.change_kind, "estimate")
                test.not_nil((event.external_id :: string):match("^%x+$"))
                test.is_nil(body.item_id)
            end
        end)

        test.it("publishes the estimate crossing once when Threads refuses the first append", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin)
            local item = steps.create(board, "task", { [ORIGINAL] = 100 })
            log(admin, board, item, "crossing-retry")
            test.eq(#over_at(admin, board, (assert(steps.get(board, item))).as_of), 0)
            test.eq(#estimate_events(admin, attachment), 0)

            local faults = assert(store.get("app:estimate_append_faults"))
            assert(faults:set(attachment, true, 240))
            local binding = "kickside.core:threads_binding"
            local original = assert(registry.get(binding))
            local native = assert(registry.get(binding))
            native.id = "app:estimate_append_native"
            native.data.contracts[1].default = false
            local replacement = assert(registry.get(binding))
            replacement.data.contracts[1].methods.append_events = "app:fail_estimate_append_once"
            local changes = assert(registry.snapshot()):changes()
            changes:create(native)
            changes:update(replacement)
            assert(changes:apply())

            local ok, matches = pcall(function()
                return over_at(admin, board, estimate(board, item, 50))
            end)
            changes = assert(registry.snapshot()):changes()
            changes:update(original)
            changes:delete(native.id)
            assert(changes:apply())
            local fault = faults:get(attachment)
            faults:release()

            assert(ok, matches)
            test.is_nil(fault, "Threads consumed the one-shot fault")
            local events = estimate_events(admin, attachment)
            test.eq(#events, 1)
            test.eq(assert(json.decode(events[1].body)).change_kind, "estimate")
            test.eq(#matches, 1)
            test.eq(matches[1].id, item)
            test.is_true(steps.call(board, "time.totals", { item = item }).over_estimate)
        end)

        test.it("keeps the filter current for a restricted item without publishing its transition", function()
            local admin, holder = scoped.admin(), scoped.member()
            local board, attachment = setup(admin, holder)
            local created = assert(holder.call("apply", { ops = { { op = "create", type = "task",
                values = { title = "Private", level = "private", [ORIGINAL] = 100 } } } }, board.id)).outcomes[1]
            test.eq(created.status, "applied")
            local item = created.item
            test.eq(admin.http("POST", "/" .. board.id .. "/get", { item = { id = item } }).status, 404)
            log(holder, board, item, "restricted")
            local edited = assert(holder.call("apply", { ops = { { op = "set", item = item,
                values = { [ORIGINAL] = 50 } } } }, board.id)).outcomes[1]
            test.eq(edited.status, "applied")
            local visible = assert(holder.call("get", { item = { id = item } }, board.id))
            test.eq(visible.item.values[ORIGINAL], 50)
            local matches = over_at(holder, board, visible.as_of)
            test.eq(#matches, 1)
            test.eq(matches[1].id, item)
            test.eq(#over_at(admin, board, visible.as_of), 0)
            test.eq(#estimate_events(admin, attachment), 0)
            test.eq(activate(board, 5), attachment)
            caught_up(board, steps.call(board, "get_schema", {}).as_of :: integer)
            sweep(time.now())
            test.eq(retained(attachment, item), 1)
            test.eq(#estimate_events(admin, attachment), 0)
        end)

        test.it("hides worklogs on trash, restores retained time and drains moved-out scopes", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin)
            local destination, other = setup(admin)
            local item = steps.create(board, "task", { [ORIGINAL] = 50 })
            local first = log(admin, board, item, "keep")
            local second = log(admin, board, item, "deleted")
            assert(mutation(admin, board, "delete", { id = second.id, expected_version = second.version }))
            test.eq(steps.one(board, { op = "delete", item = item }).status, "applied")
            test.eq(#over_at(admin, board, steps.call(board, "query", {}).as_of), 0)
            test.eq(retained(attachment, item), 1)
            test.eq(steps.one(board, { op = "restore", item = item }).status, "applied")
            test.eq(log(admin, board, item, "keep").id, first.id)
            test.eq(#over_at(admin, board, (assert(steps.get(board, item))).as_of), 1)
            local moved = steps.call(board, "move", {
                item = item, to_board = destination.id, key = "retire",
                map = { type = {}, state = {}, fields = {}, relations = {} },
            })
            steps.moved(board, moved)
            caught_up(board, steps.call(board, "query", {}).as_of :: integer)
            sweep(time.now())
            local keys, err = storage.with_db(function(db)
                return storage.with_tx(db, function(tx) return item_repo.page_keys(tx, attachment, "", 2) end)
            end)
            assert(keys, steps.detail(err))
            test.eq(#keys, 0, "the moved item's fence is physically removed")
            test.eq(retained(attachment, item), 0)
            test.eq(retained(other), 0)
        end)

        test.it("retires rows missed by the feed when a projection is rebuilt", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin, nil, true)
            local item = steps.create(board, "task", { [ORIGINAL] = 100 })
            local live = steps.create(board, "task")
            log(admin, board, item, "gone")
            log(admin, board, live, "live")
            local cursor = steps.projection(board, PROJECTION)
            steps.call(board, "pause_projection", { thread_id = board.id, cursor_id = cursor.id })
            purge(board, item)
            test.eq(retained(attachment, item), 1)
            test.eq(activate(board, 5), attachment)
            caught_up(board, steps.call(board, "query", {}).as_of :: integer)
            sweep(time.now())
            test.eq(retained(attachment, item), 0)
            test.eq(retained(attachment, live), 1)
        end)

        test.it("retires a purged item's projection rows while keeping a live peer", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin, nil, true)
            local purged = steps.create(board, "task")
            local live = steps.create(board, "task")
            log(admin, board, purged, "purged")
            log(admin, board, live, "live")
            purge(board, purged)
            caught_up(board, steps.call(board, "query", {}).as_of :: integer)
            sweep(time.now())
            test.eq(retained(attachment, purged), 0)
            test.eq(retained(attachment, live), 1)
        end)

        test.it("drains an exact attachment on deactivation and board deletion", function()
            local admin = scoped.admin()
            local board, retired = setup(admin)
            local item = steps.create(board, "task")
            for i = 1, 51 do log(admin, board, item, "old-" .. i) end
            test.eq(retained(retired), 51)
            steps.deleted(board, retired, nil, function()
                steps.call(board, "apply_schema", { declaration = { plugins = {} } })
            end)
            steps.deleted(board, retired)
            local active = activate(board)
            test.is_true(retired ~= active)
            log(admin, board, item, "new")
            local removed, err = storage.with_db(function(db)
                return storage.with_tx(db, function(tx)
                    local row, read_err = attachment_repo.lock(tx, retired)
                    return row == nil, read_err
                end)
            end)
            assert(not err, steps.detail(err))
            test.is_true(removed, "the retired attachment's fence is physically removed")
            test.eq(retained(retired), 0)
            test.eq(retained(active), 1)
            local deletion = steps.call(board, "delete", {})
            steps.deleted(board, active)
            steps.deleted(board, board.id, deletion.job_id)
            test.eq(retained(active), 0)
        end)

        test.it("drains expired rows in bounded batches and returns the next UTC deadline", function()
            local admin = scoped.admin()
            local board, attachment = setup(admin)
            local item = steps.create(board, "task", { [ORIGINAL] = 200 })
            local day = 24 * time.HOUR
            local now = time.now():utc()
            local expired_day = now:add(-363 * day):format("2006-01-02")
            local retained_day = now:add(-362 * day):format("2006-01-02")
            assert(mutation(admin, board, "create", { item = item, key = "retained", minutes = 60, work_date = retained_day }))
            local ids = {}
            for i = 1, 51 do
                local entry = assert(mutation(admin, board, "create", {
                    item = item, key = "expired-" .. i, minutes = 5, work_date = expired_day,
                }))
                ids[#ids + 1] = entry.id
            end
            table.sort(ids)
            local early, early_err = storage.with_db(function(db) return worklog_repo.expired(db, expired_day, 50) end)
            assert(early, steps.detail(early_err))
            test.eq(#early, 0, "logs dated on the cutoff are still retained")
            local page, err = storage.with_db(function(db) return worklog_repo.expired(db, retained_day, 50) end)
            assert(page, steps.detail(err))
            test.eq(#page, 50)
            for i, row in ipairs(page) do
                test.eq(row.attachment_id, attachment)
                test.eq(row.entry_id, ids[i])
            end
            local due = now:add(2 * day)
            local report = sweep(due)
            test.is_true(report.needs_continue)
            test.eq(retained(attachment), 2)
            report = sweep(due)
            test.is_false(report.needs_continue)
            test.eq(retained(attachment), 1)
            local total = steps.call(board, "time.totals", { item = item })
            test.eq(total.direct_minutes, 60)
            test.eq(total.entry_count, 1)
            test.is_false(total.over_estimate)
            local group = steps.call(board, "time.totals", { from = retained_day, to = retained_day }).groups[1]
            test.eq(group.minutes, 60)
            test.eq(group.entry_count, 1)
            test.eq(report.deadline_ms, assert(time.parse("2006-01-02", retained_day)):add(365 * day):unix_nano() // 1000000)
        end)
    end)
end

return { run = test.run_cases(define) }
