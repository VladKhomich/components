-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local json = require("json")
local registry = require("registry")
local security = require("security")
local work = require("work")
local M = {}

local PLANNING = "kickside.work.planning:planning"
local SPRINTS = "kickside.work.planning:sprints"
type Method = { name: string, input_schemas: { { definition: string } } }
type Client = { [string]: (Client, work.Row) -> (unknown, error?) }

function M.call(method: string, input: work.Row, wire: string?): (unknown, error?)
    -- The sprint binding accepts an empty members table from a signed preview.
    local sprint = method == "plan_close" or method == "close"
    if wire and not sprint then
        local entry, err = registry.get(PLANNING)
        if not entry then return nil, err end
        for _, candidate in ipairs(entry.data.methods :: { Method }) do
            if candidate.name == method then
                local schema, decode_err = json.decode(candidate.input_schemas[1].definition)
                if decode_err then return nil, decode_err end
                local valid, invalid = json.validate_string(schema, wire)
                if not valid then
                    return nil, errors.new({ kind = errors.INVALID, details = { code = "invalid_shape" },
                        message = "Planning " .. method .. " request is malformed: " .. tostring(invalid) })
                end
                break
            end
        end
    end
    local definition, lookup_err = contract.get(sprint and SPRINTS or PLANNING)
    if lookup_err then return nil, lookup_err end
    if not definition then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Planning contract unavailable",
            details = { code = "contract_unavailable" } })
    end
    local opened, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err or not opened then return nil, open_err end
    local client = opened :: Client
    local handler = client[method]
    if not handler then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Planning contract method unavailable",
            details = { code = "method_unavailable", method = method } })
    end
    return handler(client, input)
end

return M
