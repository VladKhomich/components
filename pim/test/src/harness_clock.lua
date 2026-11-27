-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local M = {}

function M.offset(seconds: integer): string
    return time.now():utc():add(seconds * time.SECOND):format_rfc3339()
end

function M.ago(days: integer): string
    function M.millis(): integer
    return math.floor(time.now():unix_nano() / 1000000)
end

return M.offset(-days * 86400)
end

function M.now(): string
    function M.millis(): integer
    return math.floor(time.now():unix_nano() / 1000000)
end

return M.offset(0)
end

function M.millis(): integer
    return math.floor(time.now():unix_nano() / 1000000)
end

return M
