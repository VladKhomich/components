-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}
local DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

function M.iso_date(value: string): boolean
    local year, month, day = value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not year then return false end
    local y, m, d = tonumber(year) :: number, tonumber(month) :: number, tonumber(day) :: number
    local days = DAYS[m]
    if not days then return false end
    local leap_day = m == 2 and (y % 400 == 0 or y % 4 == 0 and y % 100 ~= 0)
    return d >= 1 and d <= days + (leap_day and 1 or 0)
end

function M.iso_time(value: string): string?
    if M.iso_date(value) then return value end
    local stem, fraction = value:match("^(.-)%.(%d+)Z$")
    if not stem then stem, fraction = value:match("^(.-)Z$"), "" end
    if not stem or #fraction > 9 then return nil end
    local day, hour, minute, second = stem:match("^(.-)T(%d%d):(%d%d):(%d%d)$")
    if not day or not M.iso_date(day) or tonumber(hour) >= 24 or tonumber(minute) >= 60 or tonumber(second) >= 60 then
        return nil
    end
    return stem .. "." .. (fraction .. "000000000"):sub(1, 9) .. "Z"
end

function M.within(day: string, start: unknown, finish: unknown): boolean
    return type(start) == "string" and type(finish) == "string"
        and start:sub(1, 10) <= day and day <= finish:sub(1, 10)
end

return M
