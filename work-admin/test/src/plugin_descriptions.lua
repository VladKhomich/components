-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local json = require("json")
local M = {}

local settings_types = [[
[
    {"id":"app:settings_integer_field","title":"Installed integer field","form":"int","indexes":["none","number"]},
    {"id":"app:settings_reference_field","title":"Installed reference field","form":"ref","config_schema":{"type":"object","properties":{"target":{"type":"string"}},"required":["target"]}},
    {"id":"app:settings_quantity_field","title":"Installed measurement field","form":"quantity","config_schema":{"type":"object","properties":{"canonical":{"type":"string"},"units":{"type":"object"}},"required":["canonical","units"]}}
]
]]

function M.settings_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:ui_attachment",
        manifest = "app:settings_plugin_custody",
        capabilities = { field_types = assert(json.decode(settings_types)) },
    }
end

function M.ui_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Board enhancements",
        attachment = "app:ui_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { threshold = { ["type"] = "integer", minimum = 1, default = 1 } },
            additionalProperties = false,
        },
        manifest = "app:ui_plugin_custody",
        capabilities = {
            guards = {
                { id = "app:admin_check", title = "Check release title", reads = { "title" } },
                { id = "app:hidden_check", title = "Hidden check" },
            },
            field_types = {
                { id = "app:score_type", title = "Score", form = "int", indexes = { "number" },
                    config_schema = { type = "object", required = { "limit" }, properties = { limit = { type = "integer", minimum = 1 } } } },
            },
            ui_apps = {
                { id = "app:admin_board_app", title = "Release app", icon = "tabler:rocket", page = "/releases" },
                { id = "app:invalid_board_app", title = "Invalid app", icon = "tabler:rocket", page = "//external" },
            },
            scopes = {
                { id = "app:admin_filter", title = "Release filter", filters = { release = { type = "text", ops = { "eq" } } } },
                { id = "app:hidden_filter", title = "Hidden filter" },
            },
            tools = { { id = "kickside.work.traits:get_schema", access = "read" } },
        },
    }
end

function M.forbidden_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:ui_attachment",
        manifest = "app:forbidden_plugin_custody",
        capabilities = {
            ui_apps = { { id = "app:forbidden_board_app", title = "Forbidden app", icon = "tabler:rocket", page = "/forbidden" } },
        },
    }
end

function M.malformed_ui_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Invalid enhancement",
        attachment = "app:ui_attachment",
        config_schema = { ["type"] = "object", properties = { amount = { ["type"] = "integer" } } },
        manifest = "app:malformed_ui_plugin_custody",
        capabilities = { projections = { { kind = "app:malformed_projection", input = "unsupported" } } },
    }
end

return M
