-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Calls Work and platform contracts under the fixture actor.
local contract = require("contract")
local security = require("security")
local component = require("component")
local funcs = require("funcs")
local registry = require("registry")
local component_envelope = require("component_envelope")
local uuid = require("uuid")

local M = {}

local BOARD_METHODS = {
    apply = true, apply_schema = true, bulk = true, bulk_status = true, count = true, create = true,
    configure_plugin = true, get = true, get_schema = true, list_history = true, list_packs = true,
    move = true, move_status = true, pack_apply = true, pack_plan = true, plugin_context = true, query = true,
}

type Service = { [string]: (Service, unknown) -> (unknown, error?) }

local function open(contract_id: string, binding: string?, context: { [string]: string }?): (Service?, error?)
    local def, err = contract.get(contract_id)
    if err or not def then return nil, err or errors.new({ kind = errors.NOT_FOUND, message = "no contract " .. contract_id }) end
    local acting, aerr = def:with_actor(security.actor())
    if aerr or not acting then return nil, aerr or errors.new({ kind = errors.PERMISSION_DENIED, message = "actor refused" }) end
    local scoped, serr = acting:with_scope(security.scope())
    if serr or not scoped then return nil, serr or errors.new({ kind = errors.PERMISSION_DENIED, message = "scope refused" }) end
    if context then scoped = scoped:with_context(context) end
    local opened, oerr = scoped:open(binding)
    if oerr or not opened then return nil, oerr or errors.new({ kind = errors.PERMISSION_DENIED, message = "open refused" }) end
    return opened :: Service, nil
end

local function invoke(service: Service, method: string, arg: unknown): (unknown, error?)
    local fn = service[method]
    if not fn then return nil, errors.new({ kind = errors.INVALID, message = "no method " .. method }) end
    return fn(service, arg)
end

function M.register_schemaless(): (unknown, error?)
    local id = uuid.v4()
    local result, err = assert(component.get_service()):register({
        component_id = id, impl_id = "kickside.work.binding:board", meta = { title = "Schema-less board" },
        additional_access = { { subject_id = "kickside.work.execution", subject_type = "service",
            access_mask = component.ACCESS.ADMIN | component.ACCESS.READ | component.ACCESS.WRITE } },
    })
    if err then return nil, err end
    local failure = component_envelope.error_of(result, "register")
    if failure then return nil, failure end
    local threads, open_err = open("kickside.core:threads")
    if not threads then return nil, open_err end
    local _, thread_err = invoke(threads, "ensure_thread", {
        component_id = id, impl_id = "kickside.work.binding:board", thread_class = "work.board",
    })
    if thread_err then return nil, thread_err end
    return { board_id = id }, nil
end

function M.run(input: unknown): (unknown, error?)
    local op, id, req = input.op, input.board_id, input.request or {}
    if op == "register_schemaless" then return funcs.call("app:register_schemaless_board") end
    if op == "contract_request" then
        local service, err = open(req.contract, req.binding)
        if err or not service then return nil, err end
        return invoke(service, req.method, req.value)
    end
    if BOARD_METHODS[op] then
        if op ~= "create" and op ~= "list" and id ~= nil and req.board_id == nil then req.board_id = id end
        local service, err = open("kickside.work:board")
        if not service then return nil, err end
        return invoke(service, op, req)
    end
    if op == "direct" then return funcs.call(req.target, req.input) end
    if op == "declaration" then return registry.get(req.id) end
    if op == "settle" then
        local threads, err = open("kickside.core:threads")
        if not threads then return nil, err end
        return invoke(threads, "catch_up_projection", { thread_id = id, kind = "kickside.work:board_model", max_ticks = 1000 })
    end
    if op == "grant" then
        local service = assert(component.get_service())
        return service:grant_subtree({ root_component_id = id, subject = { subject_id = req.subject_id, subject_type = req.subject_type or "user" },
            access_mask = req.mask })
    end
    if op == "get_meta" then
        return assert(component.get_service()):get({ component_id = id })
    end
    if op == "delete" then
        local service, err = component.get_service()
        if err or not service then return nil, err end
        local result, derr = service:delete({ component_id = id, child_policy = req.child_policy })
        if derr then return nil, derr end
        local failure = component_envelope.error_of(result, "delete")
        if failure then return nil, failure end
        return result, nil
    end
    return nil, errors.new({ kind = errors.INVALID, message = "unknown op " .. tostring(op) })
end

return M
