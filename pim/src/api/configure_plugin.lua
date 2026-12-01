-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local types = require("types")
local function handler() access.command(function(catalog: types.Catalog) return catalog.configure_plugin end) end
return { handler = handler }
