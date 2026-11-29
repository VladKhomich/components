-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local request = require("request")

return {
    plan_close = request.endpoint(client.sprints, function(handle, input) return handle:plan_close(input) end),
    close = request.endpoint(client.sprints, function(handle, input) return handle:close(input) end),
    plan_sprint = request.endpoint(client.planning, function(handle, input) return handle:plan_sprint(input) end, "plan_sprint"),
    move_dates = request.endpoint(client.planning, function(handle, input) return handle:move_dates(input) end, "move_dates"),
    check_capacity = request.endpoint(client.planning, function(handle, input) return handle:check_capacity(input) end, "check_capacity"),
    set_capacity = request.endpoint(client.planning, function(handle, input) return handle:set_capacity(input) end, "set_capacity"),
    workload = request.endpoint(client.planning, function(handle, input) return handle:workload(input) end, "workload"),
    roadmap = request.endpoint(client.planning, function(handle, input) return handle:roadmap(input) end, "roadmap"),
}
