-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local defaults = require("defaults")
local plugins = require("plugins")
local types = require("types")

local M = {}

function M.effective(plugin: types.Plugin, own: types.JsonObject?): (types.JsonObject?, error?)
    local app: types.JsonObject = {}
    if plugin.settings then
        local read, err = defaults.namespace(plugin.settings :: string)
        if err or not read then return nil, err end
        app = read
    end
    return plugins.merged(plugin, app, own)
end

return M
