-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/schema - the declaration and compiled schema.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.get_schema end, { int = { "generation" } })
end

return { handler = handler }
