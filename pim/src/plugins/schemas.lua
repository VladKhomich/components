-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local plugin_schema = require("plugin_schema")
local types = require("types")
local values = require("values")

local M = {}

function M.resolve(plugin: types.Described, ctx: types.ResolveContext): (types.PluginSchema?, error?)
    return plugin_schema.resolve(plugin.id, plugin.schema, "kickside.pim:schema_provider",
        { catalog_id = ctx.catalog_id, plugin = plugin.id, config = ctx.config, current = ctx.current }, values.canonical)
end

return M
