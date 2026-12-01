-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/links - products referencing a target.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_links end, { text = { "kind", "target" }, int = { "limit" }, json = { "after" } })
end

return { handler = handler }
