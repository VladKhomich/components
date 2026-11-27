-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/product - one product by sku or id, with resolved values.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.get end, { product = true, json = { "context" }, int = { "min_seq" } })
end

return { handler = handler }
