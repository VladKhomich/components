-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local types = require("types")
local M = {}

local function cutoffs(effective: types.Policy, event_ms: integer?, snapshot: types.Deadline,
    cached: { [integer]: string }): (types.RetentionCutoffs?, { [string]: integer }?, error?)
    local windows = {
        trash = (effective.trash_days :: integer) * 86400000,
        tombstone = (effective.tombstone_days :: integer) * 86400000,
        audit = (effective.audit_days :: integer) * 86400000,
        interval = (effective.interval_days :: integer) * 86400000,
        event = event_ms,
    }
    local cut: { [string]: string } = {}
    for name, ms in pairs(windows) do
        local at = cached[ms]
        if not at then
            local shifted, err = clock.shift(snapshot, -ms)
            if err or not shifted then return nil, nil, err end
            at = shifted
            cached[ms] = at
        end
        cut[name] = at
    end
    return cut :: types.RetentionCutoffs, windows, nil
end

function M.prepare(board_id: string, floor: integer, boundary: integer?, after: string?, effective: types.Policy,
    event_ms: integer?, snapshot: types.Deadline, cached: { [integer]: string }): (types.RetentionVisit?, error?)
    local cut, windows, err = cutoffs(effective, event_ms, snapshot, cached)
    if err or not cut or not windows then return nil, err end
    if boundary == nil then
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "Work board thread not found" })
    end
    return { board_id = board_id, floor = floor, boundary = boundary, after = after, cutoffs = cut, windows = windows }, nil
end

return M
