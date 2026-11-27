-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local db = require("db")
local estimate = require("estimate")
local totals = require("aggregate_repo")
local types = require("types")
local work = require("work")
local M = {}

function M.item(view: work.ItemView, total: totals.Total?): types.Summary
    local minutes, count = total and total.minutes or 0, total and total.entry_count or 0
    local original = view.values[estimate.ORIGINAL] :: integer?
    return { item = view.id, minutes = minutes, entry_count = count,
        original_minutes = original, remaining_minutes = view.values[estimate.REMAINING] :: integer?,
        over_estimate = estimate.over(minutes, count, original) }
end

function M.summary(board_id: string, ids: { string }): (types.SummaryResult?, error?)
    local ctx, err = board.context(board_id)
    if not ctx then return nil, err end
    local wanted: { [string]: boolean } = {}
    for _, id in ipairs(ids) do wanted[id] = true end
    local views, read_err = board.items(ctx, wanted)
    if not views then return nil, read_err end
    local visible: { string } = {}
    for id in pairs(views) do visible[#visible + 1] = id end
    return db.with_db(function(ex: db.DB): (types.SummaryResult?, error?)
        local stored, total_err = totals.items(ex, ctx.attachment_id, visible)
        if not stored then return nil, total_err end
        local items: { types.Summary } = {}
        for _, id in ipairs(ids) do
            if views[id] then
                items[#items + 1] = M.item(views[id], stored[id])
                views[id] = nil
            end
        end
        return { items = items }, nil
    end)
end

return M
