-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")
local M = {}

function M.date_order(input: work.GuardRequest): work.GuardResult
    local start = input.item.values.planning_start :: string?
    local finish = input.item.values.planning_end :: string?
    if start and finish and start > finish then
        return { allow = false, findings = { { code = "planning_dates_out_of_order", message = "Start must be on or before end." } } }
    end
    return { allow = true, findings = {} }
end

return M
