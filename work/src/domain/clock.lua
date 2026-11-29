-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Instants Work compares: command and read deadlines, and the canonical
-- RFC3339 UTC timestamps stored as TEXT so they compare as text.
local time = require("time")
local types = require("types")

local M = {}

local STAMP = "2006-01-02T15:04:05.000000000Z"

-- deadline offsets a captured instant.
function M.deadline(ms: integer, now: time.Time): types.Deadline
    local instant = now:utc():add(ms * time.MILLISECOND)
    return { at = instant:format(STAMP), ns = instant:unix_nano() }
end

-- shift derives a cutoff from a captured instant.
function M.shift(snapshot: types.Deadline, ms: integer): (string?, error?)
    local instant, err = time.parse(time.RFC3339, snapshot.at)
    if err or not instant then return nil, err end
    return instant:add(ms * time.MILLISECOND):format(STAMP), nil
end

-- passed reports whether the deadline is behind us.
function M.passed(d: types.Deadline, now: time.Time): boolean
    return now:unix_nano() >= d.ns
end

-- timestamp formats an instant as canonical RFC3339 UTC.
function M.timestamp(now: time.Time): string
    return now:utc():format(STAMP)
end

-- offset shifts a captured instant.
function M.offset(seconds: integer, now: time.Time): string
    return now:utc():add(seconds * time.SECOND):format(STAMP)
end

return M
