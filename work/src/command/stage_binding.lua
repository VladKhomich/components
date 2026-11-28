-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Schema admission validates both principals; only apply provisions the constant
-- board child. The selected installer owns interruption recovery and collisions.
local component = require("component")
local component_types = require("component_types")
local execution_identity = require("execution_identity")
local identifiers = require("identifiers")
local automations = require("automations")
local failure = require("failure")
local writer = require("writer")
local types = require("types")
local command_types = require("command_types")
local M = {}
local SYNC = "kickside.sync:sync"
local SOURCE = "kickside.work.events:stage_entered_port"
local SINK = "kickside.work.sink:stage_launch_port"

function M.matches(child: component_types.ComponentRow, board_id: string): boolean
    if child.parent_id ~= board_id or child.impl_id ~= SYNC then return false end
    local context = child.private_context or {}
    local input = context._portable_input
    return type(input) == "table" and input.sink_port == SINK
        and type(input.sink_config) == "table" and input.sink_config.board_id == board_id
        and type(input.trigger) == "table" and input.trigger.source == SOURCE
        and type(input.trigger.config) == "table" and input.trigger.config.thread_id == board_id
end

local function bound(compiled: types.Compiled): boolean
    for _, p in ipairs(compiled.processes) do
        for _, state in ipairs(p.states) do if state.run and state.run.flow_ref then return true end end
    end
    return false
end

local function validate(request: command_types.StageBindingRequest): error?
    for _, p in ipairs(request.compiled.processes) do
        for _, state in ipairs(p.states) do
            local ref = state.run and state.run.flow_ref
            if ref then
                local _, access_err = component.validate_access(ref.id, component.ACCESS.READ)
                if access_err then return access_err :: error end
            end
        end
    end
    return nil
end

-- Creation has no stored execution identity yet. Validate the target under
-- the creator's authority; schema admission checks the registered identity.
function M.preflight(request: command_types.StageBindingRequest): (boolean?, error?)
    local err = validate(request)
    if err then return nil, err end
    return true, nil
end

function M.selected(request: command_types.StageBindingRequest): (boolean?, error?)
    local aerr = writer.require_access(request.board_id, writer.admin_access())
    if aerr then return nil, aerr end
    local context, cerr = component.get_private_context(request.board_id)
    if cerr then return nil, cerr :: error end
    local identity = context and context[execution_identity.CONTEXT_KEY]
    local valid, ierr = execution_identity.validate(identity)
    if not valid then return nil, ierr :: error? end
    local principal = (identity :: { principal: types.PrincipalDecl }).principal
    if writer.actor_id() ~= execution_identity.actor_key(principal) then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "launcher requires the stored board principal", details = { code = "stage_launch_principal_denied" } })
    end
    local err = validate(request)
    if err then return nil, err end
    if not request.install then return true, nil end
    local id, id_err = identifiers.uuid("kickside.work.launcher.v1\0" .. request.board_id)
    if id_err or not id then return nil, id_err end
    local existing, eerr = component.list_system({ component_ids = { id },
        include = { placement = true, private_context = true }, limit = 1 })
    if eerr then return nil, eerr :: error end
    local child = existing and existing[1]
    if child and not M.matches(child, request.board_id) then
        return nil, errors.new({ kind = errors.CONFLICT, message = "owned launcher ID is occupied", details = { code = "stage_launcher_occupied" } })
    end
    local installed, install_err = automations.install_type_selected(SYNC, {
        title = "Work stage launcher", enabled = true,
        trigger = { v = 2, source = SOURCE, config = { thread_id = request.board_id }, backfill = "none" },
        sink_port = SINK, sink_config = { board_id = request.board_id }, transform = { kind = "none" },
    }, { component_id = id, parent_id = request.board_id, request_id = "work/stage-launcher/v1", principal = principal })
    if install_err then return nil, install_err :: error end
    if not installed then return nil, errors.new({ kind = errors.INTERNAL, message = "launcher installation returned no acknowledgement",
        details = { code = "stage_launcher_unacknowledged" } }) end
    return true, nil
end

function M.admit(request: command_types.StageBindingRequest): (boolean?, error?)
    local aerr = writer.require_access(request.board_id, writer.admin_access())
    if aerr then return nil, aerr end
    if not bound(request.compiled) then return true, nil end
    local err = validate(request)
    if err then return nil, err end
    local context, cerr = component.get_private_context(request.board_id)
    if cerr then return nil, cerr :: error end
    local identity = context and context[execution_identity.CONTEXT_KEY]
    if not identity then return nil, failure.invalid("board holds no execution identity", { code = "board_identity_absent" }) end
    local valid, ierr = execution_identity.validate(identity)
    if not valid then return nil, ierr :: error? end
    if writer.actor_id() ~= execution_identity.actor_key((identity :: { principal: types.PrincipalDecl }).principal) then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "launcher requires the stored board principal", details = { code = "stage_launch_principal_denied" } })
    end
    local result, run_err = execution_identity.run_as(identity, "kickside.work.command:stage_binding_selected", request,
        { deferred_owner = "kickside.work.command:stage_binding", execution_root = request.board_id })
    return result :: boolean?, run_err :: error?
end
return M
