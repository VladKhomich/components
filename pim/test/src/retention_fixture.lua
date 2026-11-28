-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local time = require("time")
local database = require("database")
local maintenance_repo = require("maintenance_repo")
local M = {}

M.DAY = 86400

function M.at(seconds: integer): string
    return time.unix(seconds, 0):utc():format(time.RFC3339)
end

function M.pass(now: integer, policy: { [string]: integer }?, observe_cleanup: string?)
    local result, err = funcs.call("app:retention_pass", { now = now, policy = policy, observe_cleanup = observe_cleanup })
    return assert(result, tostring(err))
end

function M.drain(now: integer, policy: { [string]: integer }?)
    local start = assert(database.with_db(function(db) return maintenance_repo.position(db) end))
    local complete = start.catalog_id == "" and 1 or 2
    local result
    for _ = 1, 300 do
        result = M.pass(now, policy)
        if result.sweep_complete then
            complete = complete - 1
            if complete == 0 then return end
        end
    end
    error("retention did not finish at " .. M.at(now) .. " (last page deleted "
        .. tostring(result.deleted) .. " rows, visited " .. tostring(result.catalogs) .. " catalogs)")
end

return M
