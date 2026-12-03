-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local json = require("json")
local defaults = require("defaults")
local clock = require("clock")
local types = require("types")
local M = {}
M.KEYS = {
    storage_batch = true,
    plugin_projection_batch = true,
    plugin_discovery_batch = true,
    projection_catchup_ticks = true,
    cleanup_batch = true,
    rebuild_batch = true,
    rebuild_batches_per_run = true,
    migration_batch = true,
    migration_batches_per_run = true,
    rebalance_batch = true,
    rebalance_batches_per_run = true,
    pack_steps_per_run = true,
    operation_batches_per_run = true,
    plugin_batch = true,
    plugin_batches_per_run = true,
    command_deadline_ms = true,
    read_deadline_ms = true,
    retention_batch = true,
    bulk_batch_items = true,
    bulk_batch_ops = true,
}

local function invalid_setting(key: string, range: string): error
    return errors.new({ kind = errors.INVALID, message = key .. " is an integer in " .. range,
        details = { code = "invalid_setting", key = key } })
end

function M.validate(key: string, value: unknown, schema: unknown): error?
    if type(schema) ~= "table" then return invalid_setting(key, "a declared range") end
    local rule = schema :: { type: string?, minimum: integer?, maximum: integer? }
    if rule.type ~= "integer" or not rule.minimum or not rule.maximum then return invalid_setting(key, "a declared range") end
    local valid, err = json.validate(schema, value)
    if valid then return nil end
    if err and err:kind() ~= errors.INVALID then return err end
    return invalid_setting(key, rule.minimum .. ".." .. rule.maximum)
end

function M.read(): (types.OperationalLimits?, error?)
    local values, err = defaults.namespace("kickside.work")
    if err then return nil, err end
    if not values then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Work operational settings are missing",
            details = { code = "settings_missing" } })
    end
    local out: { [string]: integer } = {}
    for key in pairs(M.KEYS) do
        local value = values[key]
        local integer_value = type(value) == "number" and math.tointeger(value) or nil
        if not integer_value then return nil, invalid_setting(key, "a declared range") end
        out[key] = integer_value
    end
    return out :: types.OperationalLimits, nil
end
function M.deadline(key: string): (types.Deadline?, error?)
    local values, err = M.read()
    if err or not values then return nil, err end
    return clock.deadline(values[key] :: integer, time.now()), nil
end
return M
