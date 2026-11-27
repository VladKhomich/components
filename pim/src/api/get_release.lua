-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/releases/{release_id} - one release snapshot.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.get_release end, { path = { "release_id" } })
end

return { handler = handler }
