-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Committed desired configuration converges through the component service.
local child_registration = require("child_registration")
local component = require("component")
local component_envelope = require("component_envelope")
local component_types = require("component_types")
local domain = require("domain")
local M = {}

local function association(board_id: string, row: domain.PluginAttachment): (component_types.ComponentRow?, error?)
    local found, err = component.list_system({ component_ids = { row.attachment_id }, include = { private_context = true }, limit = 1 })
    if err then return nil, err :: error end
    local existing = found and found[1]
    if existing and (existing.impl_id ~= row.impl_id or not existing.private_context
        or existing.private_context.board_id ~= board_id or existing.private_context.plugin ~= row.plugin) then
        return nil, errors.new({ kind = errors.CONFLICT, message = "plugin attachment association differs", details = { code = "attachment_mismatch" } })
    end
    return existing, nil
end

function M.remove(board_id: string, row: domain.PluginAttachment, before_delete: () -> error?): error?
    local existing, aerr = association(board_id, row)
    if aerr then return aerr end
    if not existing then return nil end
    local derr = before_delete()
    if derr then return derr end
    local _, err = component.system_delete(row.attachment_id)
    if err and not (err:kind() == errors.CONFLICT and (err:details() or {}).cleanup_pending == true) then return err :: error end
    return nil
end

function M.ensure(board_id: string, row: domain.PluginAttachment, manifest: string?, actor: string?): error?
    local existing, aerr = association(board_id, row)
    if aerr then return aerr end
    if not existing then
        local registered = child_registration.register_root_attachment({
            component_id = row.attachment_id,
            impl_id = row.impl_id,
            private_context = { board_id = board_id, plugin = row.plugin, config = row.config },
            meta = { title = row.plugin },
            additional_access = actor and { { subject_id = actor, subject_type = "user",
                access_mask = component.ACCESS.ADMIN | component.ACCESS.READ | component.ACCESS.WRITE } } or nil,
        }, board_id, manifest or row.plugin)
        local refused = component_envelope.error_of(registered :: component_types.ServiceEnvelope, "register")
        if not refused or refused:kind() ~= errors.CONFLICT then return refused end
        local claimed, conflict = association(board_id, row)
        if conflict then return conflict end
        if not claimed then return refused end
        return nil
    end
    local _, uerr = component.update(row.attachment_id, { { type = "PATCH_CONTEXT", payload = { patch = { config = row.config } } } })
    return uerr :: error?
end
return M
