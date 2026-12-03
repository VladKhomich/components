-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local dates = require("dates")

type Window = { from: string, to: string }
local M = { Window = Window }
local DAY = 24 * time.HOUR
local FORMAT = "2006-01-02"
local WEEKDAY = { Mon = 0, Tue = 1, Wed = 2, Thu = 3, Fri = 4, Sat = 5, Sun = 6 }

function M.resolve(request: { from: string?, to: string?, item: string? }, today: string, cutoff: string): (Window?, error?)
    local first, last = request.from, request.to
    if not first and not last and request.item then return { from = cutoff, to = today }, nil end
    if not first or not last or first > last then
        return nil, errors.new({ kind = errors.INVALID, message = "An ordered from and to date range is required",
            details = { code = "invalid_time_query" } })
    end
    local invalid = dates.calendar_date(first) or dates.calendar_date(last)
        or dates.accept_date(first, today, cutoff) or dates.accept_date(last, today, cutoff)
    if invalid then return nil, invalid end
    return { from = first, to = last }, nil
end

function M.monday(date: string): (string?, error?)
    local day, err = time.parse(FORMAT, date)
    if not day then return nil, err end
    return day:add(-WEEKDAY[day:format("Mon")] * DAY):format(FORMAT), nil
end

function M.shift(date: string, days: integer): (string?, error?)
    local day, err = time.parse(FORMAT, date)
    if not day then return nil, err end
    return day:add(days * DAY):format(FORMAT), nil
end

return M
