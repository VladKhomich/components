-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local uuid = require("uuid")
local clock = require("clock")
local writer = require("writer")
local component = require("component")
local consts = require("consts")
local failure = require("failure")
local maintenance_repo = require("maintenance_repo")
local types = require("types")
local asset_repo = require("asset_repo")
local database = require("database")
local persist_types = require("persist_types")

local M = {}

function M.reserve(catalog_id: string, version_id: string, lease: string): (types.CommandResult?, error?)
    local access_err = writer.require_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    return writer.run(catalog_id, nil, {asset_id = version_id}, nil, function(db: persist_types.Executor): (types.Plan?, error?)
        local deleting, err = maintenance_repo.cleanup_pending(db, catalog_id)
        if err then return nil, err end
        if deleting then return nil, failure.catalog_not_initialized() end
        local event: types.Event = {type = consts.EVENTS.ASSET_RESERVED, subject = "assets", body = {asset_id = version_id, lease_until = lease}}
        return {result = {}, events = {event}}, nil
    end)
end

function M.adopt(catalog_id: string, upload_id: string): (string?, error?)
    local version = uuid.v7()
    local lease = clock.offset(15 * 60)
    local reserved, reserve_err = M.reserve(catalog_id, version, lease)
    if reserve_err or not reserved then return nil, reserve_err end
    -- Confirm the live reservation before copying bytes outside the catalog transaction.
    local pending, pending_err = database.with_db(function(db: persist_types.Executor)
        return asset_repo.require_reservation(db, catalog_id, version, lease)
    end)
    if pending_err or not pending then return nil, pending_err end
    local adopted, adopt_err = funcs.call("kickside.uploads:adopt_component_upload",
        { component_id = catalog_id, version_id = version, upload_id = upload_id, lease_until = lease })
    if adopt_err then return nil, failure.coded(adopt_err, "asset_adopt_failed") end
    if not adopted then return nil, failure.corrupt("asset adoption returned no version") end
    local _, finish_err = database.with_tx("finish catalog asset", function(tx: persist_types.Executor)
        return asset_repo.adopted(tx, catalog_id, version)
    end)
    if finish_err then return nil, finish_err end
    return version, nil
end

return M
