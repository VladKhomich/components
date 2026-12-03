-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local consts = require("consts")
local failure = require("failure")
local plugins = require("plugins")
local types = require("types")
local writer = require("writer")

local M = {}

function M.validate(id: string?, pack: string?): (string?, error?)
    if not id and not pack then return nil, nil end
    local seams, err = plugins.seams()
    if err or not seams then return nil, err end
    if pack then
        local claim = seams.claims[pack]
        if not claim or claim.conflicting or not claim.pack then
            return nil, failure.invalid("catalog UI preset is unavailable: " .. pack, { code = "invalid_pack", pack = pack })
        end
        id = id or claim.pack.ui_app
    end
    local claim = id and seams.claims[id]
    if not claim or claim.conflicting or not claim.app then
        return nil, failure.invalid("catalog UI app is unavailable: " .. tostring(id), { code = "invalid_ui_app", ui_app = id })
    end
    return id, nil
end

function M.update(id: string, binding: string): (types.UpdateResult?, error?)
    local rows, err = component.query({ component_ids = { id }, impl_ids = { consts.CATALOG_IMPL },
        access_mask = component.ACCESS.ADMIN, limit = 1 })
    if err then return nil, failure.coded(err, "catalog_access_denied") end
    if not rows or not rows[1] then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "catalog access denied",
            details = { code = "catalog_access_denied" } })
    end
    if binding == "" then
        local reconcile_err = writer.reconcile_plugins(id)
        if reconcile_err then return nil, reconcile_err end
        local _, clear_err = component.set_meta(id, {}, { trusted_runtime = true, delete_keys = { "pim_ui_app" } })
        if clear_err then return nil, failure.coded(clear_err, "catalog_meta_write_failed") end
        return { catalog_id = id }, nil
    end
    local _, validation_err = M.validate(binding)
    if validation_err then return nil, validation_err end
    local reconcile_err = writer.reconcile_plugins(id)
    if reconcile_err then return nil, reconcile_err end
    local _, set_err = component.set_meta(id, { pim_ui_app = binding }, { trusted_runtime = true })
    if set_err then return nil, failure.coded(set_err, "catalog_meta_write_failed") end
    return { catalog_id = id, ui_app = binding }, nil
end

return M
