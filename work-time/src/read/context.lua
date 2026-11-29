-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local board = require("board")
local component = require("component")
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
    local can_log = false
    if enabled and ctx.access.write then
        local _, denied = component.validate_access(ctx.attachment_id, component.ACCESS.WRITE)
        if denied and not errors.is(denied, errors.PERMISSION_DENIED) then return nil, denied end
        can_log = denied == nil
    end
    local sprints, capability_err = sprint_reference.available()
    if capability_err then return nil, capability_err end
    local today, cutoff = dates.dates(time.now())
    return { rounding_minutes = settings.rounding_minutes, entry_visibility = settings.entry_visibility,
        min_date = cutoff, max_date = today, can_log = can_log, capabilities = { sprints = sprints == true } }, nil
end

return { context = context }
