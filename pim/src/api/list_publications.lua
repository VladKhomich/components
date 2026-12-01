-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/publications - a channel publication feed.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_publications end, { text = { "channel" }, int = { "limit" }, json = { "after" } })
end

return { handler = handler }
