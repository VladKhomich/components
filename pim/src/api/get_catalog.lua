-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.get_catalog end, {})
end

return { handler = handler }
