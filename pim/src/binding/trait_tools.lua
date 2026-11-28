-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local plugins = require("plugins")
local requests = require("requests")
local binding_types = require("binding_types")

local M = {}

local function contribute(context: binding_types.Context, read_only: boolean): (binding_types.Contribution?, error?)
    local id = context.catalog_id
    local err = requests.parse("get_schema", { catalog_id = id })
    if err then return nil, err end
    return plugins.tools(id :: string?, read_only)
end

function M.reads(_prompt: string, context: binding_types.Context): (binding_types.Contribution?, error?)
    return contribute(context, true)
end

function M.working(_prompt: string, context: binding_types.Context): (binding_types.Contribution?, error?)
    return contribute(context, false)
end

return M
