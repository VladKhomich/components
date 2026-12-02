-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local board = require("board")
local config = require("config")
local dates = require("dates")
local sprint_reference = require("sprint_reference")
local types = require("types")

local function context(request: { board_id: string, item: string? }): (types.TimeContext?, error?)
    local ctx, err = board.context(request.board_id)
    if not ctx then return nil, err end
    local settings = ctx.settings
    local enabled = #settings.item_types > 0
    if request.item then
        local item, item_err = board.item(ctx, request.item)
        if not item then return nil, item_err end
        enabled = config.accepts_item(settings, item.type)
    end
    local sprints, capability_err = sprint_reference.open()
    if capability_err then return nil, capability_err end
    local today, cutoff = dates.dates(time.now())
    return { rounding_minutes = settings.rounding_minutes, entry_visibility = settings.entry_visibility,
        min_date = cutoff, max_date = today, can_log = enabled and ctx.access.write, capabilities = { sprints = sprints ~= nil } }, nil
end

return { context = context }
