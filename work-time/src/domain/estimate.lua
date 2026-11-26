-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {
    ORIGINAL = "time_original_minutes",
    REMAINING = "time_remaining_minutes",
}

function M.over(minutes: integer, entry_count: integer, original: unknown): boolean
    return entry_count > 0 and type(original) == "number" and minutes > original
end

function M.add(a: integer, b: integer): (integer?, error?)
    if (b > 0 and a > math.maxinteger - b) or (b < 0 and a < math.mininteger - b) then
        return nil, errors.new({ kind = errors.INVALID, message = "Time total exceeds the supported integer range",
            details = { code = "time_read_limit" } })
    end
    return a + b, nil
end

return M
