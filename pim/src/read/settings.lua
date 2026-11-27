-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Reads the PIM deployment defaults from the kickside.pim settings namespace.
local handles = require("handles")
local policy = require("policy")
local failure = require("failure")
local types = require("types")
local persist_types = require("persist_types")
local catalog_repo = require("catalog_repo")

local M = {}

local SETTINGS_CONTRACT = "kickside.settings:settings"
local NAMESPACE = "kickside.pim"

-- namespace reads every effective value of a settings namespace (a plugin's
-- app-level values); a settings failure is an error.
function M.namespace(ns: string): (types.JsonObject?, error?)
    local client, err = handles.open(SETTINGS_CONTRACT)
    if err then return nil, err end
    local res, gerr = (client :: types.SettingsClient):get_namespace({ namespace = ns })
    if gerr then return nil, failure.coded(gerr :: error, "settings_unavailable") end
    if type(res) ~= "table" or res.success ~= true then
        if type(res) == "table" and type(res.error) == "userdata" then return nil, failure.coded(res.error :: error, "settings_unavailable") end
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "settings namespace unreadable",
            details = { code = "settings_unavailable", namespace = ns } })
    end
    local values = res.values
    if type(values) ~= "table" then return nil, errors.new({ kind = errors.INTERNAL, retryable = false, message = "settings namespace is not an object", details = { code = "settings_value_invalid", namespace = ns } }) end
    return values :: types.JsonObject, nil
end

function M.read(): (types.Policy?, error?)
    local values, err = M.namespace(NAMESPACE)
    if err or not values then return nil, err end
    for key in pairs(policy.KEYS) do
        local value = values[key]
        local bad = policy.check(key, value)
        if bad then
            return nil, errors.new({ kind = value == nil and errors.UNAVAILABLE or errors.INTERNAL,
                retryable = value == nil, message = bad,
                details = { code = value == nil and "settings_unavailable" or "settings_value_invalid",
                    namespace = NAMESPACE, key = key } })
        end
    end
    return policy.effective(values :: types.Policy), nil
end

function M.catalog_policy(ex: persist_types.Executor, catalog_id: string): (types.Policy?, error?)
    local base, err = M.read()
    if err or not base then return nil, err end
    local catalog, read_err = catalog_repo.get(ex, catalog_id)
    if read_err then return nil, read_err end
    return policy.effective(base, catalog and catalog.compiled.policy or nil), nil
end

return M
