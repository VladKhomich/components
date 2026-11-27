-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local reader = require("reader")
local estimate = require("estimate")
local input = require("input")
local snapshot = require("snapshot")
local store = require("store")
local document = require("document")
local rules = require("rules")
local values = require("values")
local work = require("work")
local types = require("types")
local time_types = require("time_types")
local M = {}

local SUBTREE_PAGE = 512

function M.estimate(board: work.Board, item: work.Item, code: string): number?
    local field = board.model.fields[code]
    if not field or not rules.field(board, field, "read", item.document) then return nil end
    local value = document.value(item.document, field.id)
    if type(value) == "number" then return value end
    if field.form == "dec" and field.cardinality == "one" and type(value) == "table" then
        return tonumber(values.dec_string(value :: work.Dec))
    end
    return nil
end

-- The same bounded admission is used for requested cards and sprint estimate members.
function M.visible(tx: storage.Transaction, ctx: types.Context, ids: { string }): ({ types.Summary }?, error?)
    if #ids == 0 then return {}, nil end
    local result, err = reader.visible_totals(tx, ctx, ids)
    if err or not result then return nil, err end
    local visible: { string } = {}
    local by_id: { [string]: types.Row } = {}
    for _, row in ipairs(result) do
        local id = row.item_id :: string
        visible[#visible + 1], by_id[id] = id, row
    end
    if #visible == 0 then return {}, nil end
    local values, value_err = store.items(tx, ctx.board.board_id, visible)
    if value_err or not values then return nil, value_err end
    local summaries: { [string]: types.Summary } = {}
    for _, item in ipairs(values) do
        local totals = by_id[item.item_id]
        local minutes = math.tointeger(tonumber(totals.minutes) or 0) :: integer
        local entry_count = tonumber(totals.entry_count) or 0
        local original = M.estimate(ctx.board, item, estimate.ORIGINAL)
        summaries[item.item_id] = {
            item = item.item_id, minutes = minutes, entry_count = entry_count,
            original_minutes = original, remaining_minutes = M.estimate(ctx.board, item, estimate.REMAINING),
            over_estimate = estimate.over(minutes, entry_count, original),
        }
    end
    local ordered: { types.Summary } = {}
    for _, id in ipairs(ids) do
        local summary = summaries[id]
        if summary then ordered[#ordered + 1], summaries[id] = summary, nil end
    end
    return ordered, nil
end

function M.summary(board_id: string, ids: { string }): ({ items: { types.Summary } }?, error?)
    return snapshot.run(board_id, function(tx: storage.Transaction, ctx: types.Context): ({ items: { types.Summary } }?, error?)
        local distinct: { string } = {}
        local seen: { [string]: boolean } = {}
        for _, id in ipairs(ids) do
            if not seen[id] then distinct[#distinct + 1], seen[id] = id, true end
        end
        local items, err = M.visible(tx, ctx, distinct)
        if err or not items then return nil, err end
        return { items = items }, nil
    end)
end

function M.subtree(tx: storage.Transaction, ctx: types.Context, request: types.Request): (time_types.Report?, error?)
    local root_id = request.item :: string
    local items, err = M.visible(tx, ctx, { root_id })
    if err or not items then return nil, err end
    local root = items[1]
    if not root then return nil, input.missing() end
    local matches = snapshot.matches(ctx, request, "subtree")
    local after, after_err = snapshot.open(request.cursor, matches)
    if after_err or not after then return nil, after_err end

    local rows, query_err = reader.subtree_totals(tx, ctx, root_id, (after.item :: string?) or "", SUBTREE_PAGE + 1)
    if query_err or not rows then return nil, query_err end
    local minutes = (after.minutes :: integer?) or root.minutes
    local count = math.min(#rows, SUBTREE_PAGE)
    for i = 1, count do
        local total, sum_err = estimate.add(minutes, (tonumber(rows[i].minutes) or 0) :: integer)
        if sum_err or not total then return nil, sum_err end
        minutes = total
    end
    local cursor: string?
    if #rows > SUBTREE_PAGE then
        local cursor_err
        cursor, cursor_err = snapshot.seal({ item = rows[count].item_id, minutes = minutes }, matches)
        if cursor_err then return nil, cursor_err end
    end
    return { direct_minutes = root.minutes, subtree_minutes = minutes, entry_count = root.entry_count,
        original_minutes = root.original_minutes, remaining_minutes = root.remaining_minutes, over_estimate = root.over_estimate,
        coverage = cursor and "limited" or "complete", cursor = cursor }, nil
end

return M
