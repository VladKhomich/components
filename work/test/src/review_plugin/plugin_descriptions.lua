-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local M = {}

function M.plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Change Review",
        description = "Review operational changes by risk, with a searchable register and approval audit.",
        attachment = "app.review_plugin:attachment",
        config_schema = {
            ["type"] = "object",
            additionalProperties = false,
            properties = { threshold = { ["type"] = "integer", minimum = 1, maximum = 10 } },
        },
        manifest = "app.review_plugin:plugin_custody",
        placements = {
            { kind = "view", id = "change_review", component_tag = "work-test-change-register",
                config_schema = { type = "object", properties = { show_score = { type = "boolean" } }, additionalProperties = false } },
        },
        capabilities = {
            packs = { {
                id = "app.review_plugin:pack",
                title = "Change Review",
                version = "1.0.0",
                icon = "tabler:checklist",
                description = "Review the risk of operational changes.",
                data = {
                    schema = {
                        fields = { { code = "title", form = "text" } },
                        plugins = { { use = "app.review_plugin:plugin" } },
                        scopes = { "app.review_plugin:register", "app.review_plugin:exact" },
                    },
                    views = { { id = "change-register", title = "Change register",
                        view = { type = "change_review", columns = { "title", "risk" } } } },
                    requires = { "app.review_plugin:plugin" },
                    automations = {}, traits = {},
                    starter = { items = {}, default = false },
                },
            } },
            guards = { { id = "app.review_plugin:review", reads = { "title", "risk" } } },
            field_types = {
                { id = "app.review_plugin:risk", title = "Change risk score", form = "int", indexes = { "number" },
                    config_schema = { type = "object", properties = { range = { type = "array", items = { type = "integer" }, minItems = 2, maxItems = 2 } },
                        required = { "range" }, additionalProperties = false } },
            },
            operands = { "app.review_plugin:threshold" },
            schema = { provider = "app.review_plugin:schema" },
            scopes = { { id = "app.review_plugin:register", projection = "app.review_plugin:register",
                filters = { risk = { type = "integer", ops = { "eq", "gte" } } } } },
            search_resolvers = { { id = "app.review_plugin:exact", reads = { "title" }, projection = "app.review_plugin:register" } },
            projections = {
                {
                    kind = "app.review_plugin:register",
                    input = "state",
                    worker = "app.review_plugin:state",
                },
                {
                    kind = "app.review_plugin:audit",
                    input = "events",
                    events = { "kickside.work.events:item.created" },
                    worker = "app.review_plugin:events",
                },
            },
            tools = { { id = "app.review_plugin:changes", access = "read" } },
        },
    }
end

function M.competing_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app.review_plugin:attachment",
        manifest = "app.review_plugin:competing_plugin_custody",
        capabilities = {
            preparers = { { id = "app.review_plugin:finish" } },
            schema = { template = { fields = { { code = "risk", form = "int" } } } },
        },
    }
end

return M
