-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- POST /pim/catalogs/{id}/releases - release products to channels.
local access = require("access")
local types = require("types")

local function handler()
    access.command(function(catalog: types.Catalog) return catalog.release end)
end

return { handler = handler }
