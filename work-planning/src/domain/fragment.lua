-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local work = require("work")
local M = {}

local function period(id: string, prepare: string?): work.ProcessDecl
    return {
        id = id,
        initial = "planned",
        states = {
            { id = "planned", name = "Planned", category = "unstarted", require = { "planning_name" } },
            { id = "active", name = "Active", category = "started", require = { "planning_name", "planning_start", "planning_end" } },
            { id = "closed", name = "Closed", category = "completed", require = { "planning_name" } },
        },
        transitions = {
            { id = "start", from = { "planned" }, to = "active", guards = { "kickside.work.planning.binding:date_order" } },
            { id = "close", from = { "active" }, to = "closed", prepare_command = prepare },
        },
    }
end

function M.build(config: types.Config): (types.Fragment?, error?)
    local period_fields = { "planning_name", "planning_start", "planning_end", "planning_goal" }
    local item_types: { types.FragmentType } = {
        { id = "sprint", title = "Sprint", process = "planning_sprint", fields = period_fields },
        { id = "milestone", title = "Milestone", process = "planning_period", fields = period_fields },
    }
    local by_type: { [string]: types.FragmentType } = {}
    for _, id in ipairs(config.issue_types or {}) do
        local extension = { id = id, fields = { "planning_sprint", "planning_milestone" } }
        item_types[#item_types + 1], by_type[id] = extension, extension
    end
    for _, id in ipairs(config.epic_types or {}) do
        if id == "sprint" or id == "milestone" then
            return nil, errors.new({ kind = errors.INVALID, message = "Planning periods already have dates.",
                details = { code = "planning_invalid_epic_type", item_type = id } })
        end
        local extension = by_type[id]
        if not extension then
            extension = { id = id, fields = {} }
            item_types[#item_types + 1] = extension
        end
        extension.fields[#extension.fields + 1] = "planning_start"
        if not config.epic_due_field then extension.fields[#extension.fields + 1] = "planning_end" end
    end
    return {
        fields = {
            { code = "planning_name", form = "text", title = "Name" },
            { code = "planning_start", form = "time", index = "key", title = "Start date" },
            { code = "planning_end", form = "time", index = "key", title = "End date" },
            { code = "planning_goal", form = "text", title = "Goal" },
            { code = "planning_sprint", type = "item", config = { item_type = "sprint", item_states = { "planned", "active" } },
                index = "key", track = true, title = "Current sprint" },
            { code = "planning_milestone", type = "item", config = { item_type = "milestone" }, index = "key", track = true, title = "Milestone" },
        },
        item_types = item_types,
        processes = { period("planning_period", nil), period("planning_sprint", "kickside.work.planning:prepare_close") },
    }, nil
end

return M
