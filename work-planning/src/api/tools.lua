-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local work = require("work")
local M = {}

local function tool(method: string): (work.Row) -> (work.Row?, error?)
    return function(input: work.Row): (work.Row?, error?)
        local out, err = client.call(method, input)
        if not out then return nil, err end
        local result = out :: work.Row
        result.success = true
        return result, nil
    end
end

M.plan_sprint = tool("plan_sprint")
M.move_dates = tool("move_dates")
M.check_capacity = tool("check_capacity")
M.set_capacity = tool("set_capacity")
M.workload = tool("workload")
M.roadmap = tool("roadmap")
return M
