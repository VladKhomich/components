-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local contract = require("contract")
local time = require("time")
local owner = require("owner")
local policy = require("policy")

-- Record the explicit sweep's checkpoint writes.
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
            if method == "query" and statement:find("^SELECT catalog_id, inclusive, product_after") then
                local prior = result[1]
                if prior then
                    observation.checkpoint = prior.catalog_id
                    observation.cleanup_turn = tonumber(prior.cleanup_turn)
                end
            elseif method == "execute" then
                if statement:find("^UPDATE kickside_pim_cleanup SET attempted_at=") and args[2] == catalog_id then
                    observation.attempted_at = args[1]
                elseif statement:find("^UPDATE kickside_pim_catalog SET retention_after") and args[2] == catalog_id then
                    observation.retention_after = args[1]
                elseif statement:find("^INSERT INTO kickside_pim_retention") then
                    observation.next_checkpoint = args[1]
                end
            end
            return result, nil
        end
    end })
end

local function run(input)
    local settings = assert(assert(contract.get("kickside.settings:settings")):open())
    local configured = assert(settings:get_namespace({ namespace = "kickside.pim" }))
    assert(configured.success, tostring(configured.error))
    local base = configured.values
    for key, value in pairs(input.policy or {}) do base[key] = value end
    local observation = input.observe_catalog and {} or nil
    local result = assert(database.with_db(function(db)
        local executor = observation and observe(db, observation, input.observe_catalog) or db
        return owner.sweep(executor, policy.effective(base), time.unix(input.now, 0)), nil
    end))
    assert(result.success, tostring(result.error))
    result.observation = observation
    return result
end

return { run = run }
