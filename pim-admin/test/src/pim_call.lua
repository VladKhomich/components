-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness calls retain the session's actor and installation scope.
local contract = require("contract")
local security = require("security")
local component = require("component")
local registry = require("registry")
local M = {}
type Map = { [string]: unknown }
type Service = { [string]: (Service, unknown) -> (unknown, error?) }
function M.run(input: Map): (unknown, error?)
    local op = input.op :: string
    local req = (input.request or {}) :: Map
    if op == "system_tab" then
        local entries = assert(registry.find({ [".kind"] = "registry.entry", ["meta.type"] = "ui.settings_tab" }))
        for _, entry in ipairs(entries) do
            local data = entry.data
            if data.key == "pim" and type(data.access) == "string" and security.can("access", data.access) then
                return data.access
            end
        end
        return false
    end
    if op == "grant" then
        return assert(component.get_service()):grant_subtree({ root_component_id = input.catalog_id,
            subject = { subject_id = req.subject_id, subject_type = "user" }, access_mask = req.mask })
    end
    if input.catalog_id then req.catalog_id = input.catalog_id end
    local def = assert(contract.get("kickside.pim:catalog"))
    local actor = assert(def:with_actor(security.actor()))
    local scoped = assert(actor:with_scope(security.scope()))
    local service = assert(scoped:open()) :: Service
    local fn = assert(service[op], "unknown harness operation")
    return fn(service, req)
end
return M
