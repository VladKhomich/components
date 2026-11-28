-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local assets = require("assets")
local component = require("component")
local types = require("types")
local binding_types = require("binding_types")

local M = {}

function M.asset_describe(request: binding_types.Request): ({ targets: { [string]: types.LinkTarget } }?, error?)
    local targets, err = assets.describe(request.catalog_id, request.ids)
    if err or not targets then return nil, err end
    return { targets = targets }, nil
end

function M.asset_resolve(request: binding_types.Request): ({ ids: { string } }?, error?)
    local ids, err = assets.resolve(request.catalog_id, request.ids)
    if err or not ids then return nil, err end
    return { ids = ids }, nil
end

function M.component_resolve(request: { ids: { string } }): ({ ids: { string } }?, error?)
    local ids: { string } = {}
    if #request.ids == 0 then return { ids = ids }, nil end
    local rows, err = component.query({ component_ids = request.ids, access_mask = component.ACCESS.READ })
    if err or not rows then return nil, err end
    for _, row in ipairs(rows) do ids[#ids + 1] = row.component_id end
    return { ids = ids }, nil
end

function M.component_describe(request: { ids: { string } }): ({ targets: { [string]: types.LinkTarget } }?, error?)
    local targets: { [string]: types.LinkTarget } = {}
    if #request.ids == 0 then return { targets = targets }, nil end
    local rows, err = component.query({ component_ids = request.ids, access_mask = component.ACCESS.READ, include = { meta = true } })
    if err or not rows then return nil, err end
    for _, row in ipairs(rows) do
        local title = row.meta and row.meta.title
        targets[row.component_id] = { label = type(title) == "string" and title or row.component_id }
    end
    return { targets = targets }, nil
end

return M
