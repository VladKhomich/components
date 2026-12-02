-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local storage = require("storage")
local retention = require("retention")
local test = require("test")

local TIME = "kickside.work.time:plugin"
local SCOPE = "kickside.work.time:logged_time"
local DAY = 24 * time.HOUR
local WEEKDAYS = { Mon = 0, Tue = 1, Wed = 2, Thu = 3, Fri = 4, Sat = 5, Sun = 6 }
local ITEM_COUNT = 293
local EXPIRY_PAGE = 50
local IN_FLIGHT = 12
type Map = { [string]: unknown }

local function date(instant: time.Time, offset: integer): string
    return instant:add(offset * DAY):format("2006-01-02")
end

local function setup(admin: scoped.Session): (fixture.Handle, string)
    local board = scoped.board(admin)
    steps.call(board, "apply_schema", { declaration = { plugins = { { use = TIME } } },
        plugin_configs = { [TIME] = { item_types = { "task" } } } })
    local attachment: string?
    steps.wait_for(board.id, "Time attachment readiness", function()
        local plugin = steps.call(board, "plugin_context", { plugin = TIME })
        attachment = plugin.attachment_id
        return plugin.lifecycle.state == "ready"
    end)
    return board, assert(attachment)
end

local function create_items(board: fixture.Handle, count: integer): { string }
    local items = {}
    for first = 1, count, 50 do
        local ops: { Map } = {}
        for i = first, math.min(first + 49, count) do
            ops[#ops + 1] = { op = "create", type = "task", values = { title = "Worklog item " .. i } }
        end
        local result, err = steps.apply(board, ops)
        assert(result, steps.detail(err))
        test.eq(#result.outcomes, #ops)
        for _, outcome in ipairs(result.outcomes) do
            test.eq(outcome.status, "applied")
            items[#items + 1] = outcome.item
        end
    end
    return items
end

local function write_day(actor: scoped.Session, board: fixture.Handle, items: { string }, work_date: string)
    for first = 1, #items, IN_FLIGHT do
        local pending = {}
        for i = first, math.min(first + IN_FLIGHT - 1, #items) do
            pending[#pending + 1] = assert(actor.executor:async("app:work_call", {
                op = "time.create", board_id = board.id, request = {
                    item = items[i], key = work_date .. "/" .. items[i], minutes = 5, work_date = work_date,
                },
            }))
        end
        for _, write in ipairs(pending) do
            write:response():receive()
            local result, err = write:result()
            local created = assert(result and result:data(), steps.detail(err))
            test.is_false(created.replayed)
        end
    end
end

local function sweep(now: time.Time): retention.Result
    local result, err = storage.with_db(function(db) return retention.sweep(db, now), nil end)
    assert(result, steps.detail(err))
    assert(result.success, steps.detail(result.error))
    return result
end

return { run = test.run_cases(function()
    test.describe("Work Time reporting and retention under load", function()
        test.it("pages full person-week groups when the board report exceeds the daily row limit", function()
            local admin, member = scoped.admin(), scoped.member()
            local board, attachment = setup(admin)
            steps.call(board, "grant", { subject_id = member.id, mask = 3 })
            assert(admin.call("grant", { subject_id = member.id, mask = 3 }, attachment))
            local items = create_items(board, ITEM_COUNT)
            local last_week = time.now():utc():add(-7 * DAY)
            local monday = last_week:add(-assert(WEEKDAYS[last_week:format("Mon")]) * DAY)
            for i = 0, 6 do
                local day = date(monday, i)
                write_day(admin, board, items, day)
                write_day(member, board, items, day)
            end

            local facts, fact_err = admin.call("events", {
                event_type = "kickside.work.time.events:worklog.created",
            }, attachment)
            assert(facts, steps.detail(fact_err))
            test.is_true(#facts.events >= ITEM_COUNT, "the load is backed by committed Time commands")
            local from, to = date(monday, 0), date(monday, 6)
            local _, err = board.call("time.totals", { from = from, to = to, group_by = "board" })
            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(err:details().code, "time_read_limit")
            local day_report = steps.call(board, "time.totals", { from = from, to = from, group_by = "board" })
            test.eq(day_report.groups[1].entry_count, 2 * ITEM_COUNT)
            test.eq(day_report.groups[1].minutes, 2 * ITEM_COUNT * 5)

            local request = { from = from, to = to, group_by = "person_week" }
            local first = steps.call(board, "time.totals", request)
            test.eq(#first.groups, 1)
            request.cursor = assert(first.cursor)
            local second = steps.call(board, "time.totals", request)
            test.eq(#second.groups, 1)
            test.is_nil(second.cursor)
            local authors = { admin.id, member.id }
            table.sort(authors)
            for i, group in ipairs({ first.groups[1], second.groups[1] }) do
                test.eq(group.person, authors[i])
                test.eq(group.week, from)
                test.eq(group.entry_count, ITEM_COUNT * 7)
                test.eq(group.minutes, ITEM_COUNT * 7 * 5)
            end

            local filtered = { scopes = { { id = SCOPE, where = { minutes = { gt = 0 } } } }, limit = 200 }
            local page = steps.call(board, "query", filtered)
            test.eq(#page.items, 200)
            test.is_nil(page.incomplete or nil)
            filtered.after = assert(page.after)
            local next_page = steps.call(board, "query", filtered)
            test.eq(#next_page.items, ITEM_COUNT - 200)
            test.is_nil(next_page.after)
            test.eq(steps.call(board, "count", { scopes = filtered.scopes }).total, ITEM_COUNT)
        end)

        test.it("expires a full page and its remainder while accepting new worklogs", function()
            local admin = scoped.admin()
            local board = setup(admin)
            local items = create_items(board, EXPIRY_PAGE + 1)
            local hot = items[1]
            local now = time.now():utc()
            local old, today = date(now, -363), date(now, 0)
            write_day(admin, board, items, old)
            for i = 1, 26 do
                steps.call(board, "time.create", { item = hot, key = "hot-" .. i, minutes = 5, work_date = today })
            end
            local page = steps.call(board, "time.list", { item = hot, sort = "newest", limit = 25 })
            test.eq(#page.entries, 25)
            test.not_nil(page.cursor)
            test.eq(page.entries[25].work_date, today)

            local due = now:add(2 * DAY)
            for i, expected in ipairs({ EXPIRY_PAGE, 1 }) do
                local pending = assert(admin.executor:async("app:work_call", {
                    op = "time.create", board_id = board.id, request = {
                        item = hot, key = "during-expiry-" .. i, minutes = 5, work_date = today,
                    },
                }))
                local result = sweep(due)
                pending:response():receive()
                local reply, err = pending:result()
                assert(reply and reply:data(), steps.detail(err))
                test.eq(result.deleted, expected)
                test.eq(result.needs_continue, i == 1)
            end
            local current = steps.call(board, "time.totals", { item = hot })
            test.eq(current.entry_count, 28)
            test.eq(current.direct_minutes, 140)
            local groups = steps.call(board, "time.totals", { from = old, to = today, group_by = "board" }).groups
            test.eq(groups[1].entry_count, 28)
            test.eq(groups[1].minutes, 140)
        end)
    end)
end) }
