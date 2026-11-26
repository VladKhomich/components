-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local defaults = require("defaults")
local lifecycle_calls = require("lifecycle_calls")
local plugin_shape = require("plugin_shape")
local types = require("types")

local M = {}

function M.effective(plugin: types.Described, catalog_id: string, own: types.JsonObject?): (types.JsonObject?, error?)
    local app: types.JsonObject? = nil
    if plugin.settings then
        local read, err = defaults.namespace(plugin.settings)
        if err or not read then return nil, err end
        app = read
    end
    local config, err = plugin_shape.config(plugin, app, own)
    if err or not config then return nil, err end
    local refusal = lifecycle_calls.validate_config(plugin.id, catalog_id, config)
    if refusal then return nil, refusal end
    return config, nil
end

return M
