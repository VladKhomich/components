-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = { MAX_MINUTES = 365 * 24 * 60 }

function M.round(minutes: integer, increment: integer): (integer?, error?)
    local rounded = minutes // increment
    if minutes % increment * 2 >= increment then rounded = rounded + 1 end
    if rounded > M.MAX_MINUTES // increment then
        return nil, errors.new({ kind = errors.INVALID, message = "Rounded minutes exceed the worklog limit",
            details = { code = "worklog_minutes_invalid" } })
    end
    return math.max(1, rounded) * increment, nil
end

return M
