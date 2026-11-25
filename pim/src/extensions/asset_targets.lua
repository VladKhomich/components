-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local content = require("content")
local uuid = require("uuid")
local asset_repo = require("asset_repo")
local database = require("database")
local types = require("types")
local persist_types = require("persist_types")

type Request = { catalog_id: string, ids: {string} }
local M = {}

function M.describe(request: Request): ({targets: {[string]: types.LinkTarget}}?, error?)
    local targets: {[string]: types.LinkTarget} = {}
    if #request.ids == 0 then return {targets = targets}, nil end
    for _, id in ipairs(request.ids) do
        if uuid.validate(id) then
            local active, aerr = database.with_db(function(db: persist_types.Executor)
                return asset_repo.active(db, request.catalog_id, id)
            end)
            if aerr then return nil, aerr end
            if active then
                local info, read_err = content.content_info(id)
                if read_err then return nil, read_err end
                if info and info.source_ref.component_id == request.catalog_id and info.source_ref.upload_id == id
                    and type(info.checksum) == "string" and #info.checksum == 64 then
                    targets[id] = {label = info.filename, data = {upload_id = id, checksum = info.checksum,
                        content_type = info.content_type, size = info.size}}
                end
            end
        end
    end
    return {targets = targets}, nil
end

function M.resolve(request: Request): ({ids: {string}}?, error?)
    local result, err = M.describe(request)
    if err or not result then return nil, err end
    local ids: {string} = {}
    for _, id in ipairs(request.ids) do
        if result.targets[id] then ids[#ids + 1] = id end
    end
    return {ids = ids}, nil
end

return M
