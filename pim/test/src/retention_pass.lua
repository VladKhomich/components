-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local contract = require("contract")
local time = require("time")
local owner = require("owner")
local policy = require("policy")
local assets = require("assets")

-- Observe catalog writes and reject access to the owner's singleton checkpoint.
local function observe(executor, observation, catalog_id)
    return setmetatable({}, { __index = function(_, method)
        return function(_, ...)
            local statement, args = ...
            if method == "query" or method == "execute" then
                assert(not statement:find("kickside_pim_retention", 1, true), "explicit sweep accessed the owner's checkpoint")
            end
            local result, err = executor[method](executor, ...)
            if err then return result, err end
            if method == "begin" then return observe(result, observation, catalog_id), nil end
            if method == "execute" then
                if statement:find("^UPDATE kickside_pim_cleanup SET attempted_at=") and args[2] == catalog_id then
                    observation.attempted_at = args[1]
                elseif statement:find("^UPDATE kickside_pim_catalog SET retention_after") and args[2] == catalog_id then
                    observation.retention_after = args[1]
                end
            end
            return result, nil
        end
    end })
end

local function run(input)
    if input.asset_catalog then
        return database.with_db(function(db)
            local now = time.unix(input.now, 0):utc():format(time.RFC3339)
            return assets.retain(db, input.asset_catalog, 10, now)
        end)
    end
    local settings = assert(assert(contract.get("kickside.settings:settings")):open())
    local configured = assert(settings:get_namespace({ namespace = "kickside.pim" }))
    assert(configured.success, tostring(configured.error))
    local base = configured.values
    for key, value in pairs(input.policy or {}) do base[key] = value end
    local observation = input.observe_catalog and {} or nil
    local result, err = database.with_db(function(db)
        local executor = observation and observe(db, observation, input.observe_catalog) or db
        local cursor, more, deadline, page = owner.sweep(executor, policy.effective(base), time.unix(input.now, 0), input.cursor)
        if not page.success then return nil, page.error end
        page.cursor, page.needs_continue, page.deadline_ms = cursor, more, deadline
        page.observation = observation
        return page, nil
    end)
    assert(result, tostring(err))
    return result
end

return { run = run }
