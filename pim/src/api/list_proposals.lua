-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/proposals - proposals for review.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_proposals end, { text = { "status" }, int = { "limit" }, json = { "after" } })
end

return { handler = handler }
