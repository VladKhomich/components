-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local cursor = require("cursor")
local dates = require("dates")
local db = require("db")
local reader = require("reader")
local time = require("time")
local types = require("types")
local windows = require("windows")
local M = {}

function M.list(request: types.Request): (types.Listing?, error?)
    local range, range_err = windows.resolve(request, dates.dates(time.now()))
    if not range then return nil, range_err end
    local ctx, err = board.context(request.board_id)
    if not ctx then return nil, err end
    if request.item then
        local _, denied = board.item(ctx, request.item)
        if denied then return nil, denied end
    end
    local person, person_err = board.person_filter(ctx, request.person)
    if person_err then return nil, person_err end
    local matches, match_err = cursor.context(ctx, request, "list")
    if not matches then return nil, match_err end
    local after, after_err = cursor.open(request.cursor, matches)
    if not after then return nil, after_err end
    local limit = request.limit or 50
    local rows, read_err = db.with_db(function(ex: db.DB): ({ types.Row }?, error?)
        return reader.worklog_window(ex, ctx.attachment_id, range, request.item, person,
            request.cursor and after or nil, request.sort == "newest", limit + 1)
    end)
    if not rows then return nil, read_err end
    local scanned = math.min(limit, #rows)
    local ids: { [string]: boolean } = {}
    for i = 1, scanned do
        if tonumber(rows[i].selected) ~= 0 then ids[rows[i].item_id :: string] = true end
    end
    local visible, visible_err = board.items(ctx, ids)
    if not visible then return nil, visible_err end
    local entries: { types.Worklog } = {}
    for i = 1, scanned do
        local row = rows[i]
        if tonumber(row.selected) ~= 0 and visible[row.item_id :: string] then
            local author = row.person_id :: string
            entries[#entries + 1] = {
                id = row.entry_id :: string, item = row.item_id :: string, person = author,
                work_date = row.work_date :: string, sprint = row.sprint_id :: string?, note = row.note :: string?,
                minutes = tonumber(row.minutes) :: integer, version = tonumber(row.version) :: integer,
                can_edit = ctx.access.admin or (ctx.access.write and ctx.person_id == author),
            }
        end
    end
    local next_cursor: string?
    if scanned < #rows then
        local position = rows[scanned]
        local cursor_err
        next_cursor, cursor_err = cursor.seal({ work_date = position.work_date, id = position.entry_id }, matches)
        if cursor_err then return nil, cursor_err end
    end
    return { entries = entries, cursor = next_cursor }, nil
end

return M
