-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local component = require("component")
local funcs = require("funcs")

local function fail_template_apply(req)
    local catalog = require("catalog")
    local action = require("action")
    local catalog_board = require("catalog_board")
    return catalog_board.fail_apply(function()
        if req.method == "write" then return action.write(req.value) end
        return catalog.instantiate(req.value, "request")
    end, req.after_commit)
end

local function run(input)
    local op, id, req = input.op, input.board_id, input.request or {}
    if op == "grant" or op == "revoke" then
        local service = assert(component.get_service())
        local subject = { subject_id = req.subject_id, subject_type = "user" }
        if op == "grant" then
            return service:grant_subtree({ root_component_id = id, subject = subject, access_mask = req.mask })
        end
        return service:revoke_subtree({ root_component_id = id, subject = subject })
    end
    if op == "automation_fixture" then return funcs.call("app:templates_recurring", req) end
    if op == "components" then
        return component.query({ component_ids = { req.component_id }, limit = 1 })
    end
    if op == "fail_template_apply" then return funcs.call("app:fail_template_apply", req) end
    local contract_id, binding, method, value = "kickside.work:board", nil, op, req
    if op == "contract_request" then
        contract_id, binding, method, value = req.contract, req.binding, req.method, req.value
    elseif op ~= "create" and op ~= "list" and req.board_id == nil then
        req.board_id = id
    end
    local definition, err = contract.get(contract_id)
    if err or not definition then return nil, err end
    local service, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open(binding)
    if open_err or not service then return nil, open_err end
    return service[method](service, value)
end

return { run = run, fail_template_apply = fail_template_apply }
