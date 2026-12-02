-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local reindex = require("reindex")

local M = {}

function M.probe(input)
    if input.fields.status == "ready" then
        local err = reindex.metadata_error(input.component_id)
        if err then return nil, err end
    end
    local client = assert(assert(contract.get("kickside.component:component_service")):open("app:real_component_metadata"))
    return client:set_meta(input)
end

function M.reject(input)
    if input.fields.title == "Committed title" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "fixture metadata unavailable",
            details = { code = "fixture_metadata_unavailable" } })
    end
    return M.probe(input)
end

return M
