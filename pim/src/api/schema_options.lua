-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- GET /pim/catalogs/{id}/schema/options - the types, scopes, plugins and link kinds a schema may name.
local access = require("access")
local types = require("types")

local function handler()
    access.read(function(catalog: types.Catalog) return catalog.schema_options end, {})
end

return { handler = handler }
