-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local M = {}
local CAPABILITY = "kickside.work.planning:sprint_reference"

type Sprint = { as_of: integer, items: { string }, unit: string, points_field: string?, coverage: string }
M.Sprint = Sprint

local function inactive(err: error?): boolean
    return err ~= nil and errors.is(err, errors.NOT_FOUND) and (err:details() or {}).code == "plugin_inactive"
end

local function open()
    local definition, err = contract.get(CAPABILITY)
    if not definition then
        if errors.is(err, errors.NOT_FOUND) then return nil, nil end
        return nil, err
    end
    local client, open_err = definition:open()
    if errors.is(open_err, errors.NOT_FOUND) then return nil, nil end
    return client, open_err
end

function M.resolve(board_id: string, item: string, work_date: string, sprint_id: string?): (string?, error?)
    local client, err = open()
    if not client then return nil, err end
    local result, failure = client:resolve({ board_id = board_id, item = item, work_date = work_date, sprint_id = sprint_id })
    local resolve_err = failure :: error?
    if inactive(resolve_err) then return nil, nil end
    if resolve_err then return nil, resolve_err end
    if type(result) ~= "table" or (result.sprint_id ~= nil and (type(result.sprint_id) ~= "string" or result.sprint_id == "")) then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Planning returned an invalid sprint reference",
            details = { code = "sprint_reference_invalid" } })
    end
    return result.sprint_id :: string?, nil
end

local function unavailable(): error
    return errors.new({ kind = errors.INVALID, message = "Planning sprint reports are unavailable",
        details = { code = "planning_report_unavailable" } })
end

function M.report(board_id: string, sprint_id: string, limit: integer): (Sprint?, error?)
    local client, err = open()
    if not client then return nil, err or unavailable() end
    local report, failure = client:report({ board_id = board_id, sprint_id = sprint_id, limit = limit })
    local report_err = failure :: error?
    if inactive(report_err) then return nil, unavailable() end
    if report_err then return nil, report_err end
    if not report or report.available == false then return nil, unavailable() end
    return report :: Sprint, nil
end

return M
