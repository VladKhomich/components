-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
type Row = { [string]: unknown }

local function tool(method: string): (Row) -> (Row?, error?)
    return function(input: Row): (Row?, error?)
        local out, err = client.call(method, input)
        if not out then return nil, err end
        local result = out :: Row
        result.success = true
        return result, nil
    end
end

return {
    plan_close = tool("plan_close"),
    close = tool("close"),
    plan_sprint = tool("plan_sprint"),
    move_dates = tool("move_dates"),
    check_capacity = tool("check_capacity"),
    set_capacity = tool("set_capacity"),
    workload = tool("workload"),
    roadmap = tool("roadmap"),
}
