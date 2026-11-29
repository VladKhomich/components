-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local request = require("request")

return {
    plan_close = function() return request.run("plan_close") end,
    close = function() return request.run("close") end,
    plan_sprint = function() return request.run("plan_sprint") end,
    move_dates = function() return request.run("move_dates") end,
    check_capacity = function() return request.run("check_capacity") end,
    set_capacity = function() return request.run("set_capacity") end,
    workload = function() return request.run("workload") end,
    roadmap = function() return request.run("roadmap") end,
}
