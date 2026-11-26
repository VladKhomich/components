-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local content = require("content")
local uuid = require("uuid")
local asset_repo = require("asset_repo")
local database = require("database")
local types = require("types")
local persist_types = require("persist_types")

local M = {}

function M.describe(catalog_id: string, ids: { string }): ({ [string]: types.LinkTarget }?, error?)
    local targets: {[string]: types.LinkTarget} = {}
    for _, id in ipairs(ids) do
        if uuid.validate(id) then
            local active, aerr = database.with_db(function(db: persist_types.Executor)
                return asset_repo.active(db, catalog_id, id)
            end)
            if aerr then return nil, aerr end
            if active then
                local info, read_err = content.content_info(id)
                if read_err then return nil, read_err end
                if info and info.source_ref.component_id == catalog_id and info.source_ref.upload_id == id
                    and type(info.checksum) == "string" and #info.checksum == 64 then
                    targets[id] = {label = info.filename, data = {upload_id = id, checksum = info.checksum,
                        content_type = info.content_type, size = info.size}}
                end
            end
        end
    end
    return targets, nil
end

function M.resolve(catalog_id: string, ids: { string }): ({ string }?, error?)
    local targets, err = M.describe(catalog_id, ids)
    if err or not targets then return nil, err end
    local found: { string } = {}
    for _, id in ipairs(ids) do
        if targets[id] then found[#found + 1] = id end
    end
    return found, nil
end

return M
