-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local aggregate_repo = require("aggregate_repo")
local board = require("board")
local cursor = require("cursor")
local dates = require("dates")
local db = require("db")
local estimate = require("estimate")
local input = require("input")
local reader = require("reader")
local sprint_reference = require("sprint_reference")
local summary = require("summary")
local time = require("time")
local types = require("types")
local windows = require("windows")
local work = require("work")
local M = {}

local SCAN = 4096
local WEEK_PROBES = 128

local function overflow(): error
    return errors.new({ kind = errors.INVALID, message = "Time report exceeds its read budget. Select a narrower date range or one person.",
        details = { code = "time_read_limit" } })
end

local function invalid(message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = "invalid_time_query" } })
end

local function select_items(rows: { types.Row }, ids: { [string]: boolean })
    for _, row in ipairs(rows) do
        if tonumber(row.selected) ~= 0 then ids[row.item_id :: string] = true end
    end
end

local function sum(group: types.Group, rows: { types.Row }, visible: { [string]: work.ItemView }): error?
    for _, row in ipairs(rows) do
        if tonumber(row.selected) ~= 0 and visible[row.item_id :: string] then
            local minutes, sum_err = estimate.add(group.minutes, tonumber(row.minutes) :: integer)
            if not minutes then return sum_err end
            local count, count_err = estimate.add(group.entry_count, tonumber(row.entry_count) :: integer)
            if not count then return count_err end
            group.minutes, group.entry_count = minutes, count
        end
    end
    return nil
end

local function subtree(ctx: board.Context, request: types.Request): (types.Report?, error?)
    local root_id = request.item :: string
    local views, err = board.items(ctx, { [root_id] = true })
    if not views then return nil, err end
    local root = views[root_id]
    if not root then return nil, input.missing() end
    local matches, match_err = cursor.context(ctx, request, "subtree")
    if not matches then return nil, match_err end
    local position, cursor_err = cursor.open(request.cursor, matches)
    if not position then return nil, cursor_err end
    local page, query_err = board.query(ctx, { field = "path_under", op = "has", value = root_id }, 200,
        position.after :: work.Cursor?)
    if query_err and not (errors.is(query_err, errors.PERMISSION_DENIED) and (query_err:details() or {}).code == "field_denied") then
        return nil, query_err
    end
    local ids: { string } = { root_id }
    for _, item in ipairs(page and page.items or {}) do ids[#ids + 1] = item.id end
    local totals, total_err = db.with_db(function(ex: db.DB)
        return aggregate_repo.items(ex, ctx.attachment_id, ids)
    end)
    if not totals then return nil, total_err end
    local direct = summary.item(root, totals[root_id])
    local report: types.Report = { direct_minutes = direct.minutes, entry_count = direct.entry_count,
        original_minutes = direct.original_minutes, remaining_minutes = direct.remaining_minutes,
        over_estimate = direct.over_estimate, coverage = "complete" }
    if not page then
        report.subtree = "unavailable"
        return report, nil
    end
    local minutes = (position.minutes :: integer?) or direct.minutes
    for _, item in ipairs(page.items) do
        local total = totals[item.id]
        if total then
            local added, sum_err = estimate.add(minutes, total.minutes)
            if not added then return nil, sum_err end
            minutes = added
        end
    end
    report.subtree_minutes = minutes
    if page.after then
        local continuation, seal_err = cursor.seal({ after = page.after, minutes = minutes }, matches)
        if not continuation then return nil, seal_err end
        report.cursor, report.coverage = continuation, "limited"
    end
    return report, nil
end

type Week = { person: string, day: string, week: string, rows: { types.Row } }
type WeekPage = { weeks: { Week }, person: string?, day: string? }

local function week_page(tx: db.Transaction, attachment: string, request: types.Request, range: windows.Window,
    only_person: string?, after: types.Row): (WeekPage?, error?)
    local page: WeekPage = { weeks = {}, person = (after.person :: string?) or only_person, day = (after.day :: string?) or range.from }
    local err: error?
    if not page.person then
        page.person, err = reader.next_person(tx, attachment, "")
        if err then return nil, err end
    end
    local remaining = SCAN
    for _ = 1, WEEK_PROBES do
        local person, first = page.person, page.day :: string
        if not person then break end
        local day, read_err = reader.next_date(tx, attachment, person, first, range.to)
        if read_err then return nil, read_err end
        if not day then
            page.person = nil
            if only_person then break end
            page.person, err = reader.next_person(tx, attachment, person)
            if err then return nil, err end
            page.day = range.from
        else
            page.day = day
            if remaining == 0 then break end
            local week, week_err = windows.monday(day)
            if not week then return nil, week_err end
            local last, last_err = windows.shift(week, 6)
            if not last then return nil, last_err end
            local rows, window_err = reader.daily_window(tx, attachment, {
                from = day, to = range.to < last and range.to or last,
            }, person, request.sprint, request.item, remaining + 1)
            if not rows then return nil, window_err end
            if #rows > remaining then
                if remaining == SCAN then return nil, overflow() end
                break
            end
            remaining = remaining - #rows
            page.weeks[#page.weeks + 1] = { person = person, day = day, week = week, rows = rows }
            page.day, err = windows.shift(last, 1)
            if err then return nil, err end
        end
    end
    return page, nil
end

local function week_report(ctx: board.Context, request: types.Request, range: windows.Window, person: string?): (types.Report?, error?)
    local matches, match_err = cursor.context(ctx, request, "report")
    if not matches then return nil, match_err end
    local after, after_err = cursor.open(request.cursor, matches)
    if not after then return nil, after_err end
    local page, err = db.with_db(function(ex: db.DB): (WeekPage?, error?)
        return db.with_snapshot(ex, function(tx: db.Transaction): (WeekPage?, error?)
            return week_page(tx, ctx.attachment_id, request, range, person, after)
        end)
    end)
    if not page then return nil, err end
    local ids: { [string]: boolean } = {}
    for _, week in ipairs(page.weeks) do select_items(week.rows, ids) end
    local visible, read_err = board.items(ctx, ids)
    if not visible then return nil, read_err end

    local groups: { types.Group } = {}
    local limit = request.limit or 50
    for _, week in ipairs(page.weeks) do
        if #groups == limit then
            page.person, page.day = week.person, week.day
            break
        end
        local group: types.Group = { board_id = ctx.board_id, person = week.person, week = week.week,
            sprint = request.sprint, entry_count = 0, minutes = 0 }
        local sum_err = sum(group, week.rows, visible)
        if sum_err then return nil, sum_err end
        if group.entry_count > 0 then groups[#groups + 1] = group end
    end
    local next_cursor: string?
    if page.person then
        next_cursor, err = cursor.seal({ person = page.person, day = page.day }, matches)
        if err then return nil, err end
    end
    return { coverage = "complete", groups = groups, cursor = next_cursor }, nil
end

local function compare(ctx: board.Context, sprint: sprint_reference.Sprint, attributed: { [string]: boolean },
    group: types.Group): error?
    for _, id in ipairs(sprint.items) do attributed[id] = true end
    local visible, err = board.items(ctx, attributed)
    if not visible then return err end
    local original, points = 0, 0
    local has_original = false
    for _, item in pairs(visible) do
        if sprint.unit == "points" then
            points = points + (tonumber(item.values[sprint.points_field or ""]) or 0)
        else
            local minutes = item.values[estimate.ORIGINAL] :: integer?
            if minutes then
                local total, sum_err = estimate.add(original, minutes)
                if not total then return sum_err end
                original, has_original = total, true
            end
        end
    end
    if sprint.unit == "points" then group.points = points
    elseif has_original then group.original_minutes = original end
    return nil
end

function M.totals(request: types.Request): (types.Report?, error?)
    if request.item and not (request.from or request.to or request.person or request.sprint or request.group_by) then
        local ctx, err = board.context(request.board_id)
        if not ctx then return nil, err end
        return subtree(ctx, request)
    end
    local range, range_err = windows.resolve(request, dates.dates(time.now()))
    if not range then return nil, range_err end
    if request.group_by == "sprint" and not request.sprint then return nil, invalid("Select a sprint for a sprint report") end
    if request.cursor and request.group_by ~= "person_week" then return nil, invalid("Only a person-by-week report takes a report cursor") end

    local ctx, err = board.context(request.board_id)
    if not ctx then return nil, err end
    local person, person_err = board.person_filter(ctx, request.person)
    if person_err then return nil, person_err end
    local estimates = not (person or request.item or request.group_by == "person_week")
    local sprint: sprint_reference.Sprint?
    if request.sprint then
        sprint, err = sprint_reference.report(ctx.board_id, request.sprint, estimates and SCAN or 1)
        if not sprint then return nil, err end
        ctx, err = board.context(request.board_id)
        if not ctx then return nil, err end
        if sprint.as_of ~= ctx.as_of then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Sprint membership changed during the report",
                details = { code = "planning_snapshot_changed" } })
        end
        person, person_err = board.person_filter(ctx, request.person)
        if person_err then return nil, person_err end
        estimates = estimates and not person
        if estimates and (sprint.coverage ~= "complete" or #sprint.items > SCAN) then return nil, overflow() end
    end
    local _, denied = board.item(ctx, request.item)
    if denied then return nil, denied end
    if request.group_by == "person_week" then return week_report(ctx, request, range, person) end

    local rows, read_err = db.with_db(function(ex: db.DB)
        return reader.daily_window(ex, ctx.attachment_id, range, person, request.sprint, request.item, SCAN + 1)
    end)
    if not rows then return nil, read_err end
    if #rows > SCAN then return nil, overflow() end
    local ids: { [string]: boolean } = {}
    select_items(rows, ids)
    local visible, visible_err = board.items(ctx, ids)
    if not visible then return nil, visible_err end
    local group: types.Group = { board_id = ctx.board_id, sprint = request.sprint, person = person, entry_count = 0, minutes = 0 }
    local sum_err = sum(group, rows, visible)
    if sum_err then return nil, sum_err end
    if sprint and estimates then
        local attributed: { [string]: boolean } = {}
        for id in pairs(visible) do attributed[id] = true end
        local compare_err = compare(ctx, sprint, attributed, group)
        if compare_err then return nil, compare_err end
    end
    return { coverage = "complete", groups = { group } }, nil
end

return M
