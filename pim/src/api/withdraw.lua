-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- POST /pim/catalogs/{id}/withdrawals - withdraw products from channels.
local access = require("access")
local types = require("types")

local function handler()
    access.command(function(catalog: types.Catalog) return catalog.withdraw end)
end

return { handler = handler }
