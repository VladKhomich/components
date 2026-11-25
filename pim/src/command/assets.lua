-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local uploads = require("uploads")
local uuid = require("uuid")
local clock = require("clock")
local writer = require("writer")
local component = require("component")
local asset_repo = require("asset_repo")
local database = require("database")
local persist_types = require("persist_types")

local M = {}

function M.adopt(catalog_id: string, upload_id: string): (string?, error?)
    local _, access_err = component.validate_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    local version = uuid.v7()
    local lease = clock.offset(15 * 60)
    local reserved, reserve_err = writer.reserve_asset(catalog_id, version, lease)
    if reserve_err or not reserved then return nil, reserve_err end
    -- Confirm the live reservation before copying bytes outside the catalog transaction.
    local pending, pending_err = database.with_db(function(db: persist_types.Executor)
        return asset_repo.require_reservation(db, catalog_id, version, lease)
    end)
    if pending_err or not pending then return nil, pending_err end
    local _, adopt_err = uploads.adopt(catalog_id, version, upload_id, lease)
    if adopt_err then return nil, adopt_err end
    local _, finish_err = database.with_tx("finish catalog asset", function(tx: persist_types.Executor, _dialect: string)
        local _, err = asset_repo.adopted(tx, catalog_id, version)
        if err then return nil, err end
        return true, nil
    end)
    if finish_err then return nil, finish_err end
    return version, nil
end

return M
