-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/releases - a product's releases newest first.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_releases end, { product = true, int = { "before", "limit" } })
end

return { handler = handler }
