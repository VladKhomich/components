-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local assets = require("assets")
local types = require("types")

local M = {}
type Request = { catalog_id: string, ids: { string } }

function M.asset_describe(request: Request): ({ targets: { [string]: types.LinkTarget } }?, error?)
    local targets, err = assets.targets(request.catalog_id, request.ids)
    if err or not targets then return nil, err end
    return { targets = targets }, nil
end

function M.asset_resolve(request: Request): ({ ids: { string } }?, error?)
    local targets, err = assets.targets(request.catalog_id, request.ids)
    if err or not targets then return nil, err end
    local ids: { string } = {}
    for _, id in ipairs(request.ids) do
        if targets[id] then ids[#ids + 1] = id end
    end
    return { ids = ids }, nil
end

return M
