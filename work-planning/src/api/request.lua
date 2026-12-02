-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local http_errors = require("http_errors")
local json = require("json")
local registry = require("registry")
local M = {}

function M.endpoint<Client>(open: () -> (Client?, error?),
    invoke: (Client, unknown) -> (unknown, error?), wire_method: string?): () -> ()
    return function()
        local res, req = http.response(), http.request()
        if not res or not req then return end
        local body = req:body()
        local input = body and json.decode(body) or nil
        local result, err
        if type(input) ~= "table" then
            err = errors.new({ kind = errors.INVALID, details = { code = "invalid_json" }, message = "invalid json" })
        else
            if wire_method then
                -- Preserve JSON array and object shape before dispatch converts the request to Lua values.
                local entry
                entry, err = registry.get("kickside.work.planning:planning")
                if entry then
                    for _, method in ipairs(entry.data.methods :: { { name: string, input_schemas: { { definition: string } } } }) do
                        if method.name == wire_method then
                            local schema
                            schema, err = json.decode(method.input_schemas[1].definition)
                            if schema then
                                local valid, invalid = json.validate_string(schema, body :: string)
                                if not valid then
                                    err = errors.new({ kind = errors.INVALID, details = { code = "invalid_shape" },
                                        message = "Planning " .. wire_method .. " request is malformed: " .. tostring(invalid) })
                                end
                            end
                            break
                        end
                    end
                end
            end
            if not err then
                local handle
                handle, err = open()
                if handle then result, err = invoke(handle, input) end
            end
        end
        if err then
            res:set_status(http_errors.classify(err))
            return res:write_json(http_errors.response(err))
        end
        res:set_status(http.STATUS.OK)
        return res:write_json({ success = true, data = result })
    end
end

return M
