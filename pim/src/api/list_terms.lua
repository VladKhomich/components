-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/terms - a vocabulary's terms by code.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.list_terms end, { text = { "vocabulary", "parent", "after" }, int = { "limit" }, bool = { "retired" } })
end

return { handler = handler }
