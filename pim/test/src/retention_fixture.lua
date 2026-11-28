-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local time = require("time")
local M = {}

M.DAY = 86400

function M.at(seconds: integer): string
    return time.unix(seconds, 0):utc():format(time.RFC3339)
end

function M.pass(now: integer, policy: { [string]: integer }?)
    local result, err = funcs.call("app:retention_pass", { now = now, policy = policy })
    return assert(result, tostring(err))
end

function M.drain(now: integer, policy: { [string]: integer }?)
    local blocked = {}
    for _ = 1, 300 do
        local result = M.pass(now, policy)
        for _, item in ipairs(result.blocked) do blocked[#blocked + 1] = item end
        if result.sweep_complete then return blocked end
    end
    error("retention did not finish the sweep")
end

return M
