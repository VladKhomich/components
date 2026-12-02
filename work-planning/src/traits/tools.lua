-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
type Row = { [string]: unknown }

local function tool<Client>(open: () -> (Client?, error?),
    invoke: (Client, unknown) -> (unknown, error?)): (Row) -> (Row?, error?)
    return function(input: Row): (Row?, error?)
        local handle, err = open()
        if not handle then return nil, err end
        local out, err = invoke(handle, input)
        if not out then return nil, err end
        local result = out :: Row
        result.success = true
        return result, nil
    end
end

return {
    plan_close = tool(client.sprints, function(handle, input) return handle:plan_close(input) end),
    close = tool(client.sprints, function(handle, input) return handle:close(input) end),
    plan_sprint = tool(client.planning, function(handle, input) return handle:plan_sprint(input) end),
    move_dates = tool(client.planning, function(handle, input) return handle:move_dates(input) end),
    check_capacity = tool(client.planning, function(handle, input) return handle:check_capacity(input) end),
    set_capacity = tool(client.planning, function(handle, input) return handle:set_capacity(input) end),
    workload = tool(client.planning, function(handle, input) return handle:workload(input) end),
    roadmap = tool(client.planning, function(handle, input) return handle:roadmap(input) end),
}
