-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- POST /pim/catalogs/{id}/schema - apply a schema change.
local access = require("access")
local types = require("types")

local function handler()
    access.command(function(catalog: types.Catalog) return catalog.apply_schema end)
end

return { handler = handler }
