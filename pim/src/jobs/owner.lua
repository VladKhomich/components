-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local component = require("component")
local creation_repo = require("creation_repo")
local database = require("database")

local M = {}
type Reclaimed = { removed: integer, examined: integer, more: boolean }

function M.reclaim_creations(limit: integer, days: integer): (Reclaimed?, error?)
    local before = clock.ago(days)
    local candidates, err = database.with_db(function(ex) return creation_repo.stale(ex, before, limit) end)
    if err or not candidates then return nil, err end
    if #candidates == 0 then return { removed = 0, examined = 0, more = false }, nil end

    local ids: { string } = {}
    for _, row in ipairs(candidates) do ids[#ids + 1] = row.component_id end
    local components, lookup_err = component.list_system({ component_ids = ids, limit = #ids })
    if lookup_err then return nil, lookup_err end
    local present: { [string]: boolean } = {}
    for _, row in ipairs(components or {}) do present[row.component_id] = true end

    return database.with_tx("expire creation reservations", function(tx): (Reclaimed?, error?)
        local removed = 0
        for _, row in ipairs(candidates) do
            local expired, expire_err = creation_repo.expire(tx, row, present[row.component_id] == true, before)
            if expire_err then return nil, expire_err end
            if expired then removed = removed + 1 end
        end
        return { removed = removed, examined = #candidates, more = #candidates == limit }, nil
    end)
end

return M
