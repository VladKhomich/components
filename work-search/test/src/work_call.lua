-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")

type Map = { [string]: unknown }
type Input = { op: string, board_id: string?, request: Map }
local function run(input: Input): (unknown, error?)
    local component = require("component")
    local request = input.request
    if input.op == "caller_access" then
        local security = require("security")
        return {
            index_db = security.can("db.get", "app:search_db"),
            arbitrary_method = security.can("contract.call", "unrelated_contract_method"),
        }, nil
    end
    if input.op == "components" then
        return component.query({ component_ids = { assert(input.board_id) }, limit = 1 })
    end
    if input.op == "catch_up_projection" or input.op == "pause_projection" or input.op == "resume_projection" then
        local threads = assert(assert(contract.get("kickside.core:threads")):open())
        return threads[input.op](threads, request)
    end
    if input.op == "revoke" then
        return assert(component.get_service()):revoke_subtree({ root_component_id = input.board_id,
            subject = { subject_id = request.subject_id, subject_type = "user" } })
    end
    if input.op == "grant" then
        return assert(component.get_service()):grant_subtree({ root_component_id = input.board_id,
            subject = { subject_id = request.subject_id, subject_type = "user" }, access_mask = request.mask })
    end
    if input.op == "open_resolver" then
        local def = assert(contract.get("kickside.work:search_resolver"))
        local resolver, err = def:open("kickside.work.search:key")
        if not resolver then return nil, err end
        return true, nil
    end
    request.board_id = input.board_id
    local def, err = contract.get("kickside.work:board")
    if err or not def then return nil, err end
    local client, open_err = def:open()
    if open_err or not client then return nil, open_err end
    local invoke = client[input.op]
    return invoke(client, request)
end
return { run = run }
