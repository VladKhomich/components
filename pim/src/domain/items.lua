-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local types = require("types")

local M = {}

function M.authorize_source(catalog: types.Catalog, id: string?, actor: string): (types.Source?, error?)
    if id == nil then return nil, nil end
    local source = catalog.compiled.sources[id]
    if not source then return nil, failure.unknown_source(id) end
    if next(source.principals) and not source.principals[actor] then
        return nil, errors.new({ details = { code = "source_access_denied" }, kind = errors.PERMISSION_DENIED,
            message = "principal is not bound to source " .. source.id })
    end
    return source, nil
end

return M
