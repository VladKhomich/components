-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local json = require("json")
local http_errors = require("http_errors")
local client = require("client")
local M = {}

type Body = { [string]: unknown }

function M.parse(req: http.Request, query: boolean, entry: boolean?): (Body?, error?)
    local input: Body
    if query then
        input = (req:query_params() or {}) :: Body
        if input.limit ~= nil then input.limit = tonumber(input.limit) or input.limit end
    else
        local body = req:body()
        local decoded = body and body ~= "" and json.decode(body) or nil
        if type(decoded) ~= "table" then
            return nil, errors.new({ kind = errors.INVALID, message = "invalid json", details = { code = "invalid_json" } })
        end
        input = decoded :: Body
    end
    input.board_id = req:param("board")
    if entry then input.id = req:param("id") end
    return input, nil
end

function M.reject(res: http.Response, err: error)
    res:set_status(http_errors.classify(err))
    return res:write_json(http_errors.response(err))
end

function M.run(method: string, query: boolean?, entry: boolean?)
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local input, invalid = M.parse(req, query == true, entry)
    if invalid or not input then return M.reject(res, invalid :: error) end
    local result, err = client.call(method, input)
    if err then return M.reject(res, err) end
    res:set_status(http.STATUS.OK)
    return res:write_json({ success = true, data = result })
end

return M
