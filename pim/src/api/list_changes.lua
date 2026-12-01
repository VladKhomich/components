-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/changes - the product change feed.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_changes end, { int = { "limit" }, json = { "cursor" }, list = { "families" } })
end

return { handler = handler }
