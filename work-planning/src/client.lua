-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local json = require("json")
local registry = require("registry")
local work = require("work")
local M = {}

local PLANNING = "kickside.work.planning:planning"
local SPRINTS = "kickside.work.planning:sprints"
type Method = { name: string, input_schemas: { { definition: string } } }

function M.call(method: string, input: work.Row, wire: string?): (unknown, error?)
    if method == "plan_close" or method == "close" then
        -- The binding accepts the empty members table from a signed preview.
        return client.call(method, input, SPRINTS)
    end
    if wire then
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
    return client.call(method, input, PLANNING)
end

return M
