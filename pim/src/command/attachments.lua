-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Attachments belong to the catalog lifecycle and hold each plugin's private state.
local identity = require("identity")
local component = require("component")
local registration = require("registration")
local component_types = require("component_types")
local envelope = require("envelope")
local contract = require("contract")
local types = require("types")
local values = require("values")
local M = {}

function M.ensure(catalog_id: string, plugin_id: string, manifest: string, generation: integer, kind: string, title: string?, config: types.JsonObject, expected_id: string?): (string?, boolean?, error?)
    local id, ierr = identity.attachment_id(catalog_id, plugin_id, generation)
    if ierr or not id then return nil, nil, ierr end
    local rows, rerr = component.list_system({ component_ids = { id }, include = { private_context = true }, limit = 1 })
    if rerr then return nil, nil, rerr end
    local row = rows and rows[1]
    if row then
        local context = row.private_context or {}
        if row.impl_id ~= kind or context.catalog_id ~= catalog_id
            or context.pim_plugin ~= plugin_id or context.generation ~= generation then
            return nil, nil, errors.new({ kind = errors.CONFLICT, retryable = false,
                message = "attachment does not match its catalog and activation", details = { code = "attachment_mismatch" } })
        end
        local receipt, receipt_err = component.get_identity_receipt(id)
        if receipt_err then return nil, nil, receipt_err end
        local stored = receipt :: { execution_identity: { component_id: string? }? }?
        local bound = stored and stored.execution_identity
        if not bound or bound.component_id ~= catalog_id then
            return nil, nil, errors.new({ kind = errors.CONFLICT, retryable = false,
                message = "attachment execution identity differs from its catalog", details = { code = "attachment_mismatch" } })
        end
        if not values.equal(context.config, config) then
            local _, cerr = component.update(id, { { type = "PATCH_CONTEXT", payload = { patch = { config = config } } } })
            if cerr then return nil, nil, cerr end
        end
        return id, false, nil
    end
    if expected_id ~= id then
        return nil, nil, errors.new({ kind = errors.CONFLICT, retryable = false,
            message = "attachment differs from the activation intent", details = { code = "attachment_mismatch" } })
    end
    local registered = registration.register_root_attachment({
        component_id = id, impl_id = kind,
        private_context = { catalog_id = catalog_id, pim_plugin = plugin_id, generation = generation, config = config },
        meta = { title = title or "Plugin" },
    }, catalog_id, manifest)
    local eerr = envelope.error_of(registered :: component_types.ServiceEnvelope?, "register")
    if eerr then return nil, nil, eerr end
    return id, true, nil
end

-- An uninstalled component kind cannot run its deletion hook.
function M.cleanup_ready(id: string, member_read: boolean?): (boolean?, error?)
    local query = member_read and component.query or component.list_system
    local rows, lookup_err = query({ component_ids = { id }, limit = 1 })
    if lookup_err then return nil, lookup_err end
    local row = rows and rows[1]
    if not row then return false, nil end
    local bindings, err = contract.find_implementations("kickside.contract:deletable")
    if err then return nil, err end
    for _, binding in ipairs(bindings or {}) do
        if binding == row.impl_id then return true, nil end
    end
    return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
        message = "Restore the package that provides the attachment deletion binding.",
        details = { code = "plugin_cleanup_unavailable", binding = row.impl_id } })
end

function M.remove(id: string, before_delete: (string) -> error?): error?
    local present, cleanup_err = M.cleanup_ready(id)
    if cleanup_err then return cleanup_err end
    if present then
        local detach_err = before_delete(id)
        if detach_err then return detach_err end
        local service, err = component.get_service()
        if err or not service then return err end
        local result, delete_err = service:delete({ component_id = id })
        if delete_err then return delete_err :: error end
        local envelope_err = envelope.error_of(result :: component_types.ServiceEnvelope?, "delete")
        if envelope_err then return envelope_err end
    end
    return nil
end
return M
