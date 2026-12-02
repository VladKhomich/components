-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local envelope = require("envelope")
local component_types = require("component_types")
local identifiers = require("identifiers")
local automations = require("automations")
local failure = require("failure")
local writer = require("writer")
local ownership = require("ownership")
local M = {}
-- Core refuses a board with live children before invoking its deletable callback.
function M.delete(board_id: string): (unknown, error?)
    local denied = writer.require_access(board_id, component.ACCESS.DELETE)
    if denied then return nil, denied end
    local id, ierr = identifiers.uuid("kickside.work.launcher.v1\0" .. board_id)
    if ierr or not id then return nil, ierr end
    local found, ferr = component.query({ component_ids = { id }, access_mask = component.ACCESS.DELETE,
        include = { placement = true }, limit = 1 })
    if ferr then return nil, ferr :: error end
    local child = found and found[1]
    if child then
        local context, cerr = component.get_context(id, component.ACCESS.DELETE)
        if cerr then return nil, cerr :: error end
        child.private_context = context
        if not ownership.matches(child, board_id) then
            return nil, failure.invalid("launcher ownership differs", { code = "stage_launcher_mismatch" })
        end
        local receipt, rerr = component.get_identity_receipt(id)
        if rerr then return nil, rerr :: error end
        if not receipt or not receipt.declaration_hash or receipt.execution_identity.component_id ~= board_id then
            return nil, failure.invalid("launcher ownership differs", { code = "stage_launcher_mismatch" })
        end
        local _, uerr = automations.uninstall(id)
        if uerr then return nil, uerr :: error end
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "owned launcher deletion is pending; retry board deletion",
            details = { code = "stage_launcher_delete_pending" } })
    end
    local service, serr = component.get_service()
    if serr or not service then return nil, serr :: error? end
    local result, derr = service:delete({ component_id = board_id })
    if derr then return nil, derr :: error end
    local failure = envelope.error_of(result :: component_types.ServiceEnvelope, "delete")
    if failure then return nil, failure end
    return result, nil
end
return M
