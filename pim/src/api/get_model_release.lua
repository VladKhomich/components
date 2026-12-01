-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local types = require("types")
local M = {}

function M.handler()
    access.read(function(catalog: types.Catalog) return catalog.get_model_release end, { path = { "request_id" } })
end

return M
