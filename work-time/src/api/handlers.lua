-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local client = require("client")
local csv = require("csv")
local request = require("request")
local M = {}

M.create = request.endpoint(function(handle, input) return handle:create(input) end)
M.edit = request.endpoint(function(handle, input) return handle:edit(input) end, false, true)
M.delete = request.endpoint(function(handle, input) return handle:delete(input) end, false, true)
M.list = request.endpoint(function(handle, input) return handle:list(input) end, true)
M.totals = request.endpoint(function(handle, input) return handle:totals(input) end)
M.summary = request.endpoint(function(handle, input) return handle:summary(input) end)
M.context = request.endpoint(function(handle, input) return handle:context(input) end, true)

function M.export()
    local res, req = http.response(), http.request()
    if not res or not req then return end
    local input = request.parse(req, true)
    local handle, open_err = client.time()
    if not handle then return request.reject(res, open_err :: error) end
    local report, err = handle:totals(input or {})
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
