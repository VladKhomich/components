-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness calls retain the session's actor and installation scope.
local contract = require("contract")
local security = require("security")
local component = require("component")
local envelope = require("envelope")
local funcs = require("funcs")
local uuid = require("uuid")
local M = {}
type Map = { [string]: unknown }
type Service = { [string]: (Service, unknown) -> (unknown, error?) }
function M.register_schemaless(): (unknown, error?)
    local id = uuid.v4()
    local result, err = assert(component.get_service()):register({
        component_id = id, impl_id = "kickside.work.binding:board", meta = { title = "Schema-less board" },
        additional_access = { { subject_id = "kickside.work.execution", subject_type = "service",
            access_mask = component.ACCESS.ADMIN | component.ACCESS.READ | component.ACCESS.WRITE } },
    })
    if err then return nil, err end
    local failure = envelope.error_of(result, "register")
    if failure then return nil, failure end
    local definition = assert(contract.get("kickside.core:threads"))
    local client = assert(definition:with_actor(security.actor()):with_scope(security.scope()):open())
    local _, thread_err = client:ensure_thread({ component_id = id, impl_id = "kickside.work.binding:board", thread_class = "work.board" })
    if thread_err then return nil, thread_err end
    return { board_id = id }, nil
end

function M.run(input: Map): (unknown, error?)
    local op = input.op :: string
    local req = (input.request or {}) :: Map
    if op == "prefix_registry_ready" then
        local rows, err = component.query({ impl_ids = { "kickside.work.binding:registry" }, include = { meta = false }, limit = 1 })
        if not rows then return nil, err end
        return rows[1] ~= nil, nil
    end
    if op == "register_schemaless" then return funcs.call("app:register_schemaless_board") end
    if op == "publish_flow" then return funcs.call("app:publish_flow") end
    if op == "grant" then
        return assert(component.get_service()):grant_subtree({ root_component_id = input.board_id,
            subject = { subject_id = req.subject_id, subject_type = "user" }, access_mask = req.mask })
    end
    if input.board_id then req.board_id = input.board_id end
    local def = assert(contract.get("kickside.work:board"))
    local actor = assert(def:with_actor(security.actor()))
    local scoped = assert(actor:with_scope(security.scope()))
    local service = assert(scoped:open()) :: Service
    local fn = assert(service[op], "unknown harness operation")
    return fn(service, req)
end
return M
