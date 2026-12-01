-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Function Blocks over the catalog contract: each Block is one exact method,
-- run as the Flow's caller through kickside.pim:catalog, so access and
-- validation are the contract's. The Block config names the catalog; the input
-- is the method's request without it.
local catalog_client = require("catalog_client")
local types = require("types")
local blocks_types = require("blocks_types")
local M = {}


local function block(select_method: (types.Catalog) -> unknown, timed: boolean?): (unknown) -> (unknown, error?)
    return function(args: unknown): (unknown, error?)
        local a = (type(args) == "table" and args or {}) :: blocks_types.Args
        local config = (type(a.config) == "table" and a.config or {}) :: types.JsonObject
        local catalog_id = config.catalog_id
        if type(catalog_id) ~= "string" or catalog_id == "" then
            return nil, errors.new({ kind = errors.INVALID, message = "config.catalog_id is required", details = { code = "invalid_config" } })
        end
        local input: types.JsonObject = {}
        if a.input ~= nil then
            if type(a.input) ~= "table" then
                return nil, errors.new({ kind = errors.INVALID, message = "input must be an object", details = { code = "invalid_request" } })
            end
            for key, value in pairs(a.input :: types.JsonObject) do input[key] = value end
        end
        input.catalog_id = catalog_id
        if timed then input.timeout_ms = config.timeout_ms end
        local catalog, err = catalog_client.open()
        if err or not catalog then return nil, err end
        return (select_method(catalog) :: types.CatalogMethod<types.JsonObject, unknown>)(catalog, input)
    end
end

M.get_product = block(function(catalog: types.Catalog) return catalog.get end)
M.query_products = block(function(catalog: types.Catalog) return catalog.query end)
M.apply = block(function(catalog: types.Catalog) return catalog.apply end)
M.release = block(function(catalog: types.Catalog) return catalog.release end)
M.wait_for_product = block(function(catalog: types.Catalog) return catalog.wait_for_product end, true)

return M
