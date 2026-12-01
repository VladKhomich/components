-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Committed desired configuration converges through the component service.
local child_registration = require("child_registration")
local component = require("component")
local component_envelope = require("component_envelope")
local component_types = require("component_types")
local contract = require("contract")
local domain = require("domain")
local values = require("values")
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

local function installed(impl_id: string): (boolean, error?)
    local kinds, err = contract.find_implementations("kickside.contract:component")
    if err then return false, err end
    for _, kind in ipairs(kinds or {}) do
        if kind == impl_id then return true, nil end
    end
    return false, nil
end

function M.remove(board_id: string, row: domain.PluginAttachment, before_delete: () -> error?): error?
    local existing, aerr = association(board_id, row)
    if aerr then return aerr end
    if not existing then return nil end
    local available, kerr = installed(row.impl_id)
    if kerr then return kerr end
    if not available then
        return errors.new({ kind = errors.UNAVAILABLE, retryable = true,
            message = "Restore the plugin before removing its attachment.",
            details = { code = "plugin_cleanup_unavailable", plugin = row.plugin } })
    end
    local derr = before_delete()
    if derr then return derr end
    local _, err = component.system_delete(row.attachment_id)
    if err and not (err:kind() == errors.CONFLICT and (err:details() or {}).cleanup_pending == true) then return err :: error end
    return nil
end

function M.ensure(board_id: string, row: domain.PluginAttachment, manifest: string?, actor: string?): error?
    local existing, aerr = association(board_id, row)
    if aerr then return aerr end
    if not manifest then
        return errors.new({ kind = errors.INVALID, message = "plugin custody manifest is required",
            details = { code = "plugin_invalid", plugin = row.plugin } })
    end
    if not existing then
        local available, kerr = installed(row.impl_id)
        if kerr then return kerr end
        if not available then
            return errors.new({ kind = errors.INVALID, message = row.plugin .. " attachment must name a component binding",
                details = { code = "plugin_invalid", plugin = row.plugin } })
        end
        local registered = child_registration.register_root_attachment({
            component_id = row.attachment_id,
            impl_id = row.impl_id,
            private_context = { board_id = board_id, plugin = row.plugin, config = row.config },
            meta = { title = row.plugin },
            additional_access = actor and { { subject_id = actor, subject_type = "user",
                access_mask = component.ACCESS.ADMIN | component.ACCESS.READ | component.ACCESS.WRITE } } or nil,
        }, board_id, manifest)
        local refused = component_envelope.error_of(registered :: component_types.ServiceEnvelope, "register")
        if not refused or refused:kind() ~= errors.CONFLICT then return refused end
        local claimed, conflict = association(board_id, row)
        if conflict then return conflict end
        if not claimed then return refused end
        existing = claimed
    end
    if existing.private_context and values.equal(existing.private_context.config, row.config) then return nil end
    local _, uerr = component.update(row.attachment_id, { { type = "PATCH_CONTEXT", payload = { patch = { config = row.config } } } })
    return uerr :: error?
end
return M
