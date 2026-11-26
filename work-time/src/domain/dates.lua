-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")

local M = {}
local DATE = "2006-01-02"
local DAY = 24 * time.HOUR

local function invalid(message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = "worklog_date_invalid" } })
end

function M.dates(now: time.Time): (string, string)
    return now:utc():format(DATE), now:utc():add(-364 * DAY):format(DATE)
end

function M.explicit_delete_deadline(created: string): (string?, error?)
    local day, err = time.parse(DATE, created)
    if err or not day then return nil, err end
    return day:add(30 * DAY):format(DATE), nil
end

function M.calendar_date(date: unknown): error?
    if type(date) == "string" and date:match("^%d%d%d%d%-%d%d%-%d%d$") then
        local parsed, err = time.parse(DATE, date)
        if not err and parsed and parsed:format(DATE) == date then return nil end
    end
    return invalid("Work date must be an ISO date")
end

function M.accept_date(date: string, today: string, cutoff: string): error?
    if date >= cutoff and date <= today then return nil end
    return invalid("Work date must be an ISO date within the last 365 UTC calendar days")
end

return M
