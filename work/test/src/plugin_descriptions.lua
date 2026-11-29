-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local M = {}

function M.trait_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:trait_plugin_custody",
        capabilities = {
            tools = {
                { id = "app:trait_plugin_read", access = "read" },
                { id = "app:trait_plugin_write", access = "write" },
            },
        },
    }
end

function M.consumer_private_manifest(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:consumer_private_manifest_custody",
        placements = {
            { id = "app:consumer_private_placement", kind = "panel", title = "Private placement", tag = "fixture-private", access = "admin" },
        },
    }
end

function M.work_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { threshold = { ["type"] = "integer", default = 1 } },
            additionalProperties = false,
        },
        manifest = "app:work_plugin_custody",
        placements = {
            { id = "app:consumer_card", kind = "card", tag = "fixture-badge", title = "Badge", type_ref = "task", order = -5, data = { internal = "excluded" } },
            { id = "app:consumer_drawer", kind = "panel", tag = "fixture-drawer", title = "Drawer", order = 2 },
            { id = "app:consumer_writer", kind = "panel", tag = "fixture-writer", title = "Writer", access = "write", order = 2 },
            { id = "app:consumer_admin", kind = "panel", tag = "fixture-admin", title = "Admin", target = "item", access = "admin" },
            { id = "app:consumer_board", kind = "panel", tag = "fixture-board", title = "Sprints", target = "board:sprints", order = 3 },
            { id = "app:consumer_duplicate", kind = "panel", tag = "fixture-duplicate", title = "Other sprints", target = "board:sprints", order = 3 },
            { id = "app:consumer_filter", kind = "filter", title = "Priority", target = "field:priority" },
            { id = "app:consumer_missing_field", kind = "filter", title = "Absent", target = "field:absent" },
            { id = "app:consumer_private_field", kind = "filter", title = "Private field", target = "field:private_flag" },
            { id = "app:consumer_scope", kind = "filter", title = "Scope", target = "scope:app:work_scope" },
            { id = "app:consumer_malformed", kind = "panel", tag = "InvalidTag", title = "Broken" },
        },
        capabilities = {
            field_types = {
                { id = "app:work_type", title = "Custom field type", form = "int", indexes = { "none", "number" },
                    config_schema = { type = "object", additionalProperties = false } },
            },
            scopes = { { id = "app:work_scope" } },
            ui_apps = {
                { id = "app:tracker_ui", title = "Tracker", icon = "tabler:layout-kanban", page = "/tracker" },
                { id = "app:alternate_ui", title = "Alternate", icon = "tabler:table", component = "alternate-board" },
            },
        },
    }
end

function M.hidden_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:hidden_plugin_custody",
    }
end

function M.schema_template(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:schema_template_custody",
        capabilities = {
            schema = {
                template = {
                    fields = {
                        { code = "plugin_score", form = "int", index = "number" },
                        {
                            code = "plugin_secret",
                            form = "int",
                            index = "number",
                            access = {
                                read = { { group = "app.security:work_admin" } },
                                write = { { group = "app.security:work_admin" } },
                            },
                        },
                    },
                    item_types = { { id = "task", fields = { "plugin_score", "plugin_secret" } } },
                },
            },
        },
    }
end

function M.schema_provider(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { extra = { ["type"] = "boolean" } },
            additionalProperties = false,
        },
        manifest = "app:schema_provider_custody",
        capabilities = { schema = { provider = "app:plugin_schema_binding" } },
    }
end

function M.settings_provider(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { extra = { ["type"] = "boolean" } },
            additionalProperties = false,
        },
        settings_namespace = "app.board_settings",
        manifest = "app:settings_provider_custody",
        capabilities = { schema = { provider = "app:plugin_schema_binding" } },
    }
end

function M.schema_ungranted(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:schema_ungranted_custody",
        capabilities = { schema = { provider = "app:private_schema_binding" } },
    }
end

function M.schema_unresolvable(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:schema_unresolvable_custody",
        capabilities = { schema = { provider = "app:absent_schema_binding" } },
    }
end

function M.shelf_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        comment = "Harness plugin with per-board shelf settings.",
        title = "Shelf",
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = {
                location = { ["type"] = "string" },
                reorder_days = { ["type"] = "integer", minimum = 1 },
                auto_reorder = { ["type"] = "boolean" },
            },
            required = { "location" },
            additionalProperties = false,
        },
        settings_namespace = "app.shelf",
        manifest = "app:shelf_plugin_custody",
        capabilities = {
            schema = {
                template = {
                    aspects = { { namespace = "shelf", attributes = { { code = "bin", ["type"] = "text" } } } },
                },
            },
        },
    }
end

function M.fields_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin whose fields come from a provider reading its own store.",
        config_schema = {
            ["type"] = "object",
            properties = { prefix = { ["type"] = "string" } },
            additionalProperties = false,
        },
        manifest = "app:fields_plugin_custody",
        capabilities = { schema = { provider = "app:fields_provider" } },
    }
end

function M.failing_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin whose provider fails.",
        manifest = "app:failing_plugin_custody",
        capabilities = { schema = { provider = "app:failing_provider" } },
    }
end

function M.malformed_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin whose provider answers without a fragment.",
        manifest = "app:malformed_plugin_custody",
        capabilities = { schema = { provider = "app:malformed_provider" } },
    }
end

function M.two_sources_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin naming both a template and a provider.",
        manifest = "app:two_sources_plugin_custody",
        capabilities = { schema = { template = { aspects = {} }, provider = "app:fields_provider" } },
    }
end

function M.string_template_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin whose template is not an object.",
        manifest = "app:string_template_plugin_custody",
        capabilities = { schema = { template = "aspects" } },
    }
end

function M.leaky_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin declaring a secret-shaped config property.",
        config_schema = {
            ["type"] = "object",
            properties = {
                endpoint = { ["type"] = "string" },
                auth = {
                    ["type"] = "object",
                    properties = { token = { ["type"] = "string", writeOnly = true } },
                },
            },
        },
        manifest = "app:leaky_plugin_custody",
    }
end

function M.bare_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin with no settings and no config.",
        manifest = "app:bare_plugin_custody",
    }
end

function M.listed_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        comment = "Harness plugin with a list in its config.",
        config_schema = {
            ["type"] = "object",
            properties = { tags = { ["type"] = "array", items = { ["type"] = "string" } } },
        },
        manifest = "app:listed_plugin_custody",
    }
end

function M.secret_anyOf(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { anyOf = { { ["type"] = "string", format = "password" } } } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_anyOf_custody",
    }
end

function M.secret_oneOf(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { oneOf = { { ["type"] = "string", format = "password" } } } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_oneOf_custody",
    }
end

function M.secret_allOf(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { allOf = { { ["type"] = "string", format = "password" } } } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_allOf_custody",
    }
end

function M.secret_items(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { items = { ["type"] = "string", format = "password" } } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_items_custody",
    }
end

function M.secret_additionalProperties(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { additionalProperties = { ["type"] = "string", format = "password" } } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_additionalProperties_custody",
    }
end

function M.secret_ref(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { ["$ref"] = "#/$defs/private" } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_ref_custody",
    }
end

function M.secret_recursive(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { payload = { ["$ref"] = "#/$defs/loop" } },
            ["$defs"] = {
                private = { ["type"] = "string", format = "password" },
                loop = { ["$ref"] = "#/$defs/loop" },
            },
        },
        manifest = "app:secret_recursive_custody",
    }
end

function M.model_plugin(): { [string]: unknown }
    local placements: { { [string]: unknown } } = {
        { id = "app:consumer_drawer", kind = "panel", tag = "fixture-drawer", title = "Drawer", order = 2 },
        { id = "app:consumer_operand", kind = "filter", title = "Operand", target = "operand:app:model_operand" },
        { id = "app:consumer_unknown_operand", kind = "filter", title = "Missing operand", target = "operand:app:unlisted_guard" },
    }
    for i = 1, 17 do
        placements[#placements + 1] = { id = string.format("app:consumer_%02d", i), kind = "card", title = "Overflow",
            tag = string.format("fixture-overflow-%02d", i) }
    end
    return {
        placements = placements,
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:model_plugin_custody",
        capabilities = {
            search_resolvers = {
                { id = "app:model_search" },
                { id = "app:model_search_ids" },
                { id = "app:model_search_field_ids", reads = { "title" } },
                { id = "app:model_search_admin_ids", access = "admin" },
            },
            requires = { "app:work_plugin" },
            ui_apps = { { id = "app:model_ui", title = "Model board", icon = "tabler:layout-kanban", page = "/model" } },
            guards = {
                { id = "app:model_guard", reads = { "estimate" } },
                { id = "app:model_group_guard" },
            },
            operands = { "app:model_operand" },
        },
    }
end

function M.feed_contract_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { other_attachment = { ["type"] = "string" }, target = { ["type"] = "object" } },
            additionalProperties = false,
        },
        manifest = "app:feed_contract_plugin_custody",
        capabilities = {
            projections = {
                {
                    kind = "app:feed_contract_state",
                    input = "state",
                    worker = "app:feed_contract_worker",
                },
                {
                    kind = "app:feed_contract_events",
                    input = "events",
                    events = { "kickside.work.events:item.created" },
                    worker = "app:feed_contract_worker",
                },
            },
        },
    }
end

function M.event_projection_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:event_projection_plugin_custody",
        capabilities = {
            projections = {
                {
                    kind = "app:event_fold",
                    input = "events",
                    events = { "kickside.work.events:item.created" },
                    worker = "app:plugin_event_worker",
                },
            },
        },
    }
end

function M.folding_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { fail = { ["type"] = "boolean" }, marker = { ["type"] = "string" } },
            additionalProperties = false,
        },
        manifest = "app:folding_plugin_custody",
        capabilities = {
            scopes = { { id = "app:fold_scope", projection = "app:item_fold", filters = {
                seq = { type = "integer", ops = { "eq" } }, marker = { type = "text", ops = { "eq" } },
            } } },
            search_resolvers = { { id = "app:fold_search", projection = "app:item_fold" } },
            projections = {
                { kind = "app:item_fold", input = "state", worker = "app:plugin_projection_worker" },
            },
        },
    }
end

function M.missing_worker_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:missing_worker_plugin_custody",
        capabilities = {
            projections = {
                {
                    kind = "app:missing_fold",
                    input = "events",
                    events = {},
                    worker = "app:absent_worker",
                },
            },
        },
    }
end

function M.wrong_worker_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:wrong_worker_plugin_custody",
        capabilities = {
            projections = {
                { kind = "app:wrong_fold", input = "events", events = {}, worker = "app:work_call" },
            },
        },
    }
end

function M.credential_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:credential_attachment",
        config_schema = {
            ["type"] = "object",
            properties = { marker = { ["type"] = "string" } },
            additionalProperties = false,
        },
        manifest = "app:credential_plugin_custody",
    }
end

function M.contract_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Contract",
        description = "Contract fixture",
        icon = "puzzle",
        category = "Testing",
        attachment = "app:fold_attachment",
        config_schema = {
            ["type"] = "object",
            properties = {
                nested = {
                    ["type"] = "object",
                    properties = { token = { ["type"] = "string" }, count = { ["type"] = "integer" } },
                    required = { "token", "count" },
                    additionalProperties = false,
                },
            },
            required = { "nested" },
            additionalProperties = false,
        },
        manifest = "app:contract_plugin_custody",
        capabilities = {
            projections = {
                {
                    kind = "app:state",
                    input = "state",
                    revision = 2,
                    worker = "app:plugin_projection_worker",
                },
                {
                    kind = "app:events",
                    input = "events",
                    events = { "kickside.work.events:item.purged" },
                    worker = "app:plugin_projection_worker",
                },
            },
        },
    }
end

function M.mapped_requires_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:mapped_requires_plugin_custody",
        capabilities = { requires = { hidden = "app:work_plugin" } },
    }
end

function M.mapped_seams_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:mapped_seams_plugin_custody",
        capabilities = { field_types = { hidden = { id = "app:text_type", form = "text" } } },
    }
end

function M.false_revision_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:fold_attachment",
        manifest = "app:false_revision_plugin_custody",
        capabilities = {
            projections = {
                {
                    kind = "app:false_revision",
                    input = "state",
                    revision = false,
                    worker = "app:plugin_projection_worker",
                },
            },
        },
    }
end

function M.numeric_category_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        category = 3,
        attachment = "app:fold_attachment",
        manifest = "app:numeric_category_plugin_custody",
    }
end

function M.query_text_search_plugin(): { [string]: unknown }
    return {
        interface_version = 1,
        attachment = "app:work_attachment",
        manifest = "app:query_text_search_plugin_custody",
        capabilities = { search_resolvers = { { id = "app:query_text_search_scope" } } },
    }
end

return M
