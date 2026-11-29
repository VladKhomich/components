-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local client = require("client")
local types = require("types")
local csv = require("csv")
local request = require("request")
local M = {}

function M.create() return request.run("create") end
function M.edit() return request.run("edit", false, true) end
function M.delete() return request.run("delete", false, true) end
function M.list() return request.run("list", true) end
function M.totals() return request.run("totals") end
function M.summary() return request.run("summary") end
function M.context() return request.run("context", true) end

function M.export()
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local input = request.parse(req, true)
    local data, err = client.call("totals", input or {})
    local report = data :: types.Report?
    if err or not report then
        local failure = (err or errors.new({ kind = errors.INTERNAL, message = "Time export returned no report",
            details = { code = "time_export_missing_report" } })) :: error
        return request.reject(res, failure)
    end
    if report.cursor then res:set_header("X-Work-Time-Cursor", report.cursor) end
    res:set_header("Content-Disposition", 'attachment; filename="timesheet.csv"')
    res:set_content_type("text/csv; charset=utf-8")
    res:set_status(http.STATUS.OK)
    res:write(csv.render(report))
end

return M
