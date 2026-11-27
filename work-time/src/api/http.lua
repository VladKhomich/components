-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local json = require("json")
local errors = require("errors")
local http_errors = require("http_errors")
local client = require("client")
local types = require("types")
local csv = require("csv")
local M = {}

type Body = { [string]: unknown }

local function request(req: http.Request, query: boolean, entry: boolean?): Body?
    local input: Body
    if query then
        input = (req:query_params() or {}) :: Body
        if input.limit ~= nil then input.limit = tonumber(input.limit) or input.limit end
    else
        local body = req:body()
        local decoded = body and body ~= "" and json.decode(body) or nil
        if type(decoded) ~= "table" then return nil end
        input = decoded :: Body
    end
    input.board_id = req:param("board")
    if entry then input.id = req:param("id") end
    return input
end

local function reject(res: http.Response, err: error)
    res:set_status(http_errors.classify(err))
    return res:write_json(http_errors.response(err))
end

local function run(method: string, query: boolean?, entry: boolean?)
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local input = request(req, query == true, entry)
    if not input then
        return reject(res, errors.new({ kind = errors.INVALID, message = "invalid json", details = { code = "invalid_json" } }) :: error)
    end
    local result, err = client.call(method, input)
    if err then return reject(res, err) end
    res:set_status(http.STATUS.OK)
    return res:write_json({ success = true, data = result })
end

function M.create() return run("create") end
function M.edit() return run("edit", false, true) end
function M.delete() return run("delete", false, true) end
function M.list() return run("list", true) end
function M.totals() return run("totals") end
function M.summary() return run("summary") end

function M.export()
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local input = request(req, true)
    local data, err = client.call("totals", input or {})
    local report = data :: types.Report?
    if err or not report then
        local failure = (err or errors.new({ kind = errors.INTERNAL, message = "Time export returned no report",
            details = { code = "time_export_missing_report" } })) :: error
        return reject(res, failure)
    end
    if report.cursor then res:set_header("X-Work-Time-Cursor", report.cursor) end
    res:set_header("Content-Disposition", 'attachment; filename="timesheet.csv"')
    res:set_content_type("text/csv; charset=utf-8")
    res:set_status(http.STATUS.OK)
    res:write(csv.render(report))
end

return M
