-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local time = require("time")
local M = {}

M.DAY = 86400

function M.at(seconds: integer): string
    return time.unix(seconds, 0):utc():format(time.RFC3339)
end

function M.pass(now: integer, policy: { [string]: integer }?, cursor, observe_catalog: string?)
    local result, err = funcs.call("app:retention_pass",
        { now = now, policy = policy, cursor = cursor, observe_catalog = observe_catalog })
    return assert(result, tostring(err))
end

function M.drain(now: integer, policy: { [string]: integer }?)
    local cursor
    repeat
        local page = M.pass(now, policy, cursor)
        cursor = page.cursor
    until not page.needs_continue
end

return M
