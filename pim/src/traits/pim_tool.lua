-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Agent tools invoke one exact contract method under the caller's identity.
local ctx = require("ctx")
local catalog_client = require("catalog_client")
local types = require("types")
local M = {}

local function tool(select_method: (types.Catalog) -> unknown, addressed: boolean?): (types.JsonObject) -> (types.JsonObject?, error?)
    return function(args: types.JsonObject): (types.JsonObject?, error?)
        local input: types.JsonObject = {}
        for key, value in pairs(args) do input[key] = value end
        if addressed ~= false and input.catalog_id == nil then input.catalog_id = ctx.get("catalog_id") end
        local catalog, open_err = catalog_client.open()
        if open_err or not catalog then return nil, open_err end
        local out, cerr = (select_method(catalog) :: types.CatalogMethod<types.JsonObject, unknown>)(catalog, input)
        if cerr then return nil, cerr end
        local result = out :: types.JsonObject
        result.success = true
        return result, nil
    end
end

M.list_catalogs = tool(function(catalog: types.Catalog) return catalog.list end, false)
M.get_schema = tool(function(catalog: types.Catalog) return catalog.get_schema end)
M.policy_defaults = tool(function(catalog: types.Catalog) return catalog.policy_defaults end)
M.schema_options = tool(function(catalog: types.Catalog) return catalog.schema_options end)
M.list_terms = tool(function(catalog: types.Catalog) return catalog.list_terms end)
M.query = tool(function(catalog: types.Catalog) return catalog.query end)
M.get = tool(function(catalog: types.Catalog) return catalog.get end)
M.explain = tool(function(catalog: types.Catalog) return catalog.explain end)
M.list_history = tool(function(catalog: types.Catalog) return catalog.list_history end)
M.list_links = tool(function(catalog: types.Catalog) return catalog.list_links end)
M.list_proposals = tool(function(catalog: types.Catalog) return catalog.list_proposals end)
M.list_releases = tool(function(catalog: types.Catalog) return catalog.list_releases end)
M.get_release = tool(function(catalog: types.Catalog) return catalog.get_release end)
M.get_model_release = tool(function(catalog: types.Catalog) return catalog.get_model_release end)
M.wait_for_product = tool(function(catalog: types.Catalog) return catalog.wait_for_product end)
M.list_publications = tool(function(catalog: types.Catalog) return catalog.list_publications end)
M.list_changes = tool(function(catalog: types.Catalog) return catalog.list_changes end)
M.adopt_asset = tool(function(catalog: types.Catalog) return catalog.adopt_asset end)
M.apply = tool(function(catalog: types.Catalog) return catalog.apply end)
M.propose = tool(function(catalog: types.Catalog) return catalog.propose end)
M.decide = tool(function(catalog: types.Catalog) return catalog.decide end)
M.release = tool(function(catalog: types.Catalog) return catalog.release end)
M.withdraw = tool(function(catalog: types.Catalog) return catalog.withdraw end)
M.create_catalog = tool(function(catalog: types.Catalog) return catalog.create end, false)
M.update = tool(function(catalog: types.Catalog) return catalog.update end)
M.plan_schema = tool(function(catalog: types.Catalog) return catalog.plan_schema end)
M.apply_schema = tool(function(catalog: types.Catalog) return catalog.apply_schema end)

M.configure_plugin = tool(function(catalog: types.Catalog) return catalog.configure_plugin end)
M.rebuild = tool(function(catalog: types.Catalog) return catalog.rebuild end)

return M
