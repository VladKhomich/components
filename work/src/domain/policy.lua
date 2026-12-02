-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Board policy values override application defaults.
local types = require("types")
local durations = require("durations")
local consts = require("consts")
local registry = require("registry")
local M = {}
local STAGE_DEFAULTS = { stage_timeout = "PT1H", stage_max_visits = 5 }
local SETTINGS = { audit = true, audit_days = true, trash_days = true, tombstone_days = true,
    interval_days = true, comments_per_item = true }

local function unavailable(key: string, cause: error?): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "setting kickside.work." .. key .. " is unavailable",
        details = { code = "contract_unavailable" }, cause = cause })
end

function M.check(own: unknown): error?
    if own == nil then return nil end
    if type(own) ~= "table" then return errors.new({ kind = errors.INVALID, message = "policy is an object", details = { code = "invalid_policy" } }) end
    for key, value in pairs(own :: types.JsonObject) do
        if not SETTINGS[key] and STAGE_DEFAULTS[key] == nil and key ~= "wip" then
            return errors.new({ details = { code = "invalid_policy" }, kind = errors.INVALID, message = "unknown board policy " .. key })
        end
        if key == "wip" then
            if type(value) ~= "table" then return errors.new({ kind = errors.INVALID, message = "wip is a state limit map", details = { code = "wip_policy_invalid" } }) end
            for state, rule in pairs(value :: types.Wip) do
                if type(state) ~= "string" or type(rule) ~= "table" or math.type(rule.limit) ~= "integer" or rule.limit < 0
                    or (rule.hard ~= nil and type(rule.hard) ~= "boolean") then
                    return errors.new({ kind = errors.INVALID, message = "wip limit is a nonnegative integer with optional hard boolean", details = { code = "wip_policy_invalid" } })
                end
                for name in pairs(rule) do
                    if name ~= "limit" and name ~= "hard" then return errors.new({ kind = errors.INVALID, message = "unknown wip property " .. name, details = { code = "wip_policy_invalid" } }) end
                end
            end
        elseif key == "comments_per_item" then
            if type(value) ~= "number" or math.tointeger(value) == nil or value < 1 or value > 100000 then
                return errors.new({ kind = errors.INVALID, message = "comments_per_item is an integer in 1..100000", details = { code = "invalid_policy" } })
            end
        elseif key == "stage_max_visits" then
            if type(value) ~= "number" or math.type(value) ~= "integer" or value < 1 then
                return errors.new({ kind = errors.INVALID, message = "stage_max_visits is a positive integer", details = { code = "invalid_policy" } })
            end
        elseif key == "stage_timeout" then
            local _, err = durations.duration(value)
            if err then return err end
        elseif key == "audit" then
            if value ~= "fields" and value ~= "off" then return errors.new({ details = { code = "invalid_policy" }, kind = errors.INVALID, message = "audit is fields or off" }) end
        elseif type(value) ~= "number" or math.tointeger(value) == nil or (value :: number) < 0 or (value :: number) > consts.MAX_DURATION_DAYS then
            return errors.new({ details = { code = "invalid_policy" }, kind = errors.INVALID, message = key .. " is an integer in 0.." .. consts.MAX_DURATION_DAYS })
        end
    end
    return nil
end
function M.effective(defaults: types.JsonObject, own: types.PolicyDecl?): (types.Policy?, error?)
    local values: types.JsonObject = {}
    for key in pairs(SETTINGS) do
        if defaults[key] == nil then return nil, unavailable(key) end
        values[key] = defaults[key]
    end
    for key, value in pairs(STAGE_DEFAULTS) do values[key] = defaults[key] == nil and value or defaults[key] end
    for key, value in pairs(own or {}) do values[key] = value end
    for _, key in ipairs({ "audit_days", "interval_days" }) do
        if values[key] == 0 then
            local entry, err = registry.get("kickside.work.settings:" .. key)
            if err then return nil, unavailable(key, err) end
            local rule = entry and entry.data.confirm_decrease
            local days = type(rule) == "table" and type(rule.zero) == "number" and math.tointeger(rule.zero)
            if not days then return nil, unavailable(key) end
            values[key] = days
        end
    end
    local err = M.check(values)
    if err then return nil, err end
    return values :: types.Policy, nil
end
return M
