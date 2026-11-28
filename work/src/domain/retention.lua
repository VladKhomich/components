-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local types = require("types")
local M = {}

function M.prepare(board_id: string, floor: integer, boundary: integer, after: string?, effective: types.Policy,
    snapshot: types.Deadline, cached: { [integer]: string }): (types.RetentionVisit?, error?)
    local windows = {
        trash = (effective.trash_days :: integer) * 86400000,
        tombstone = (effective.tombstone_days :: integer) * 86400000,
        audit = (effective.audit_days :: integer) * 86400000,
        interval = (effective.interval_days :: integer) * 86400000,
    }
    local cut: { [string]: string } = {}
    for name, ms in pairs(windows) do
        local at = cached[ms]
        if not at then
            local shifted, err = clock.shift(snapshot, -ms)
            if err or not shifted then return nil, err end
            at = shifted
            cached[ms] = at
        end
        cut[name] = at
    end
    return { board_id = board_id, floor = floor, boundary = boundary, after = after,
        cutoffs = cut :: types.RetentionCutoffs, windows = windows }, nil
end

return M
