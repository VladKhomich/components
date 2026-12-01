-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- POST /pim/catalogs/{id}/query - items by filter tree, text and hierarchy.
local access = require("access")
local types = require("types")

local function handler()
    access.command(function(catalog: types.Catalog) return catalog.query end)
end

return { handler = handler }
