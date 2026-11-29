-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")

local function describe(): ({ [string]: unknown }, error?)
    return {
        interface_version = 1,
        title = "Work Time",
        description = "Log time and track original and remaining estimates on Work items.",
        icon = "tabler:clock",
        category = "Time tracking",
        attachment = "kickside.work.time:attachment",
        capabilities = {
            projections = { {
                kind = "kickside.work.time:items",
                input = "state",
                worker = "kickside.work.time.command:feed",
            } },
            scopes = { {
                id = "kickside.work.time:logged_time",
                projection = "kickside.work.time:items",
                filters = { minutes = { type = "integer", ops = { "gt" } }, over_estimate = { type = "integer", ops = { "eq" } } },
            } },
            tools = {
                { id = "kickside.work.time.traits:log_time", access = "write" },
                { id = "kickside.work.time.traits:edit_worklog", access = "write" },
                { id = "kickside.work.time.traits:delete_worklog", access = "write" },
                { id = "kickside.work.time.traits:list_worklogs", access = "read" },
                { id = "kickside.work.time.traits:time_totals", access = "read" },
            },
            schema = { provider = "kickside.work.time:schema_provider" },
        },
        config_schema = {
            ["type"] = "object",
            additionalProperties = false,
            properties = {
                rounding_minutes = {
                    title = "Rounding increment in minutes",
                    description = "Round new durations to the nearest increment, with ties rounded up and a minimum of one increment.",
                    ["type"] = "integer",
                    enum = { 1, 5, 15, 30 },
                    default = 1,
                },
                entry_visibility = {
                    title = "Worklog visibility",
                    description = "All shows entries on items you can read. Self limits timesheets and CSV to your own entries unless you are a board administrator. Item totals, badges and filters are shared with everyone who can read the item.",
                    ["type"] = "string",
                    enum = { "all", "self" },
                    default = "all",
                },
                item_types = {
                    title = "Allowed item types",
                    description = "IDs of existing board item types that accept worklogs and estimates.",
                    ["type"] = "array",
                    items = {
                        ["type"] = "string",
                        pattern = "^[a-z][a-z0-9_]{0,39}$",
                    },
                    maxItems = 50,
                    uniqueItems = true,
                    default = json.decode("[]"),
                },
            },
        },
        manifest = "kickside.work.time:attachment_manifest",
        attachment_actor = "system:kickside.work.time.writer",
    }, nil
end

local function validate_config(): boolean
    return true
end

local attachment = require("attachment")

local function detached(input: { attachment_id: string }): (boolean?, error?)
    return attachment.retire(input.attachment_id)
end

return { describe = describe, validate_config = validate_config, attached = attachment.attached, detached = detached }
