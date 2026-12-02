-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local function describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Work Planning",
        description = "Adds sprints and milestones so people can plan items into time-boxed cycles.",
        icon = "tabler:calendar",
        category = "Planning and tracking",
        attachment = "kickside.work.planning:attachment",
        config_schema = {
            ["type"] = "object",
            properties = {
                issue_types = {
                    ["type"] = "array",
                    title = "Plan these item types",
                    description = "Selected item types get Current sprint and Milestone fields.",
                    maxItems = 49,
                    uniqueItems = true,
                    items = {
                        ["type"] = "string",
                        pattern = "^[a-z][a-z0-9_]{0,39}$",
                        ["not"] = { enum = { "issue", "sprint", "milestone" } },
                        ["x-choices"] = "board_item_types",
                    },
                },
                epic_types = {
                    ["type"] = "array",
                    description = "Existing epic types to extend with the Planning start date.",
                    maxItems = 49,
                    uniqueItems = true,
                    items = { ["type"] = "string", pattern = "^[a-z][a-z0-9_]{0,39}$" },
                },
                epic_due_field = {
                    ["type"] = "string",
                    description = "Existing indexed date field on configured epic types. Omit to use Planning end.",
                    pattern = "^[a-z][a-z0-9_]{0,39}$",
                },
                points_field = {
                    ["type"] = "string",
                    description = "Indexed numeric estimate field for points planning. Omit to use story_points where declared.",
                    pattern = "^[a-z][a-z0-9_]{0,39}$",
                },
            },
            additionalProperties = false,
        },
        manifest = "kickside.work.planning:attachment_manifest",
        placements = { {
            id = "kickside.work.planning:sprints_panel",
            kind = "panel",
            target = "board:sprints",
            title = "Sprints",
            tag = "kickside-work-planning-sprints",
            access = "read",
            order = 10,
        } },
        capabilities = {
            packs = { {
                id = "kickside.work.planning:pack",
                title = "Planning",
                version = "1.0.0",
                icon = "tabler:calendar",
                description = "Plan sprints and milestones and track issue membership.",
                data = {
                    additive = true,
                    schema = {
                        fields = { { code = "title", form = "text" } },
                        item_types = { { id = "issue", title = "Issue", process = "planning_issue",
                            fields = { "title", "planning_sprint", "planning_milestone" } } },
                    },
                    processes = { {
                        id = "planning_issue",
                        initial = "open",
                        states = {
                            { id = "open", name = "Open", category = "backlog" },
                            { id = "done", name = "Done", category = "completed" },
                            { id = "canceled", name = "Canceled", category = "canceled" },
                        },
                        transitions = { { id = "complete", from = { "open" }, to = "done" },
                            { id = "cancel", from = { "open" }, to = "canceled" } },
                    } },
                    requires = { "kickside.work.planning:plugin" },
                    views = {}, automations = {}, traits = {},
                    starter = { items = {}, default = false },
                },
            } },
            preparers = { { id = "kickside.work.planning:close_preparer" } },
            guards = { { id = "kickside.work.planning:date_order", reads = { "planning_start", "planning_end" } } },
            schema = { provider = "kickside.work.planning:schema_provider" },
            projections = {
                {
                    kind = "kickside.work.planning:capacity_lifecycle",
                    input = "state",
                    worker = "kickside.work.planning.command:feed",
                },
            },
            tools = {
                { id = "kickside.work.planning.traits:plan_close", access = "write" },
                { id = "kickside.work.planning.traits:close", access = "write" },
                { id = "kickside.work.planning.traits:plan_sprint", access = "write" },
                { id = "kickside.work.planning.traits:move_dates", access = "write" },
                { id = "kickside.work.planning.traits:check_capacity", access = "read" },
                { id = "kickside.work.planning.traits:set_capacity", access = "write" },
                { id = "kickside.work.planning.traits:workload", access = "read" },
                { id = "kickside.work.planning.traits:roadmap", access = "read" },
            },
        },
    }
end

local function validate_config(): boolean
    return true
end

local attachment = require("attachment")

return { describe = describe, validate_config = validate_config, attached = attachment.attached, detached = attachment.detached }
