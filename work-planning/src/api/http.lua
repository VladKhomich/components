-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local http_errors = require("http_errors")
local json = require("json")
local handlers = require("handlers")
local schemas = require("schemas")
local M = {}

local function run(method: string)
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local body = req:body()
    local input = body and json.decode(body) or nil
    local result, err
    if type(input) ~= "table" then
        err = errors.new({ kind = errors.INVALID, details = { code = "invalid_json" }, message = "invalid json" })
    else
        -- Validate null values before decoding drops them.
        local ok, invalid = json.validate_string(schemas[method].input, body)
        if ok then
            result, err = handlers[method](input)
        else
            err = errors.new({ kind = errors.INVALID, details = { code = "invalid_shape" },
                message = "Planning " .. method .. " request is malformed: " .. tostring(invalid) })
        end
    end
    if err then
        local status = http_errors.classify(err)
        res:set_status(status)
        return res:write_json(http_errors.response(err))
    end
    res:set_status(http.STATUS.OK)
    return res:write_json({ success = true, data = result })
end

function M.plan_sprint() return run("plan_sprint") end
function M.move_dates() return run("move_dates") end
function M.check_capacity() return run("check_capacity") end
function M.set_capacity() return run("set_capacity") end
function M.workload() return run("workload") end
function M.roadmap() return run("roadmap") end
return M
