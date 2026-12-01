-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}

function M.shelf_plugin()
    return {
        manifest = "app:shelf_plugin_manifest",
        interface_version = 1,
        title = "Shelf",
        settings = "app.shelf",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { location = { type = "string", minLength = 2 }, reorder_days = { type = "integer", minimum = 1 } },
            required = { "location" },
            additionalProperties = false,
        },
        schema = {
            template = {
                aspects = {
                    {
                        namespace = "shelf",
                        attributes = { { code = "bin", type = "kickside.pim.types:identifier", index = "key" } },
                    },
                },
            },
        },
    }
end

function M.zones_plugin()
    return {
        manifest = "app:zones_plugin_manifest",
        interface_version = 1,
        title = "Zones",
        attachment = "app:empty_plugin_attachment",
        schema = {
            template = {
                vocabularies = { { code = "zones" } },
                aspects = {
                    {
                        namespace = "placement",
                        attributes = { { code = "zone", type = "kickside.pim.types:select", vocabulary = "zones", index = "key" } },
                    },
                },
            },
        },
    }
end

function M.shelf_replacement_plugin()
    return {
        manifest = "app:shelf_replacement_plugin_manifest",
        interface_version = 1,
        title = "Replacement Shelf",
        attachment = "app:empty_plugin_attachment",
        schema = {
            template = {
                aspects = {
                    {
                        namespace = "shelf",
                        attributes = { { code = "bin", type = "kickside.pim.types:identifier", index = "key" } },
                    },
                },
            },
        },
    }
end

function M.seam_owner_plugin()
    return {
        manifest = "app:seam_owner_plugin_manifest",
        interface_version = 1,
        title = "Seam owner plugin",
        attachment = "app:empty_plugin_attachment",
        link_kinds = { { kind = "app.managed_location", title = "Managed location", binding = "app:managed_location_target" } },
        types = { { id = "app:contributed_text_type", title = "Plugin-owned text", form = "text" } },
    }
end

function M.link_targets_plugin()
    return {
        manifest = "app:link_targets_plugin_manifest",
        interface_version = 1, title = "Location targets", attachment = "app:empty_plugin_attachment",
        link_kinds = {
            { kind = "app.location", title = "Location", binding = "app:location_target" },
            { kind = "app.offline", title = "Offline", binding = "app:offline_target" },
        },
    }
end

function M.catalog_shell()
    return {
        manifest = "app:catalog_shell_manifest",
        interface_version = 1, title = "Catalog shell", attachment = "app:empty_plugin_attachment",
        ui_apps = {
            { id = "app:catalog_tracker_ui", title = "Tracker", icon = "tabler:packages", page = "/catalog-tracker" },
            { id = "app:catalog_alternate_ui", title = "Alternate", icon = "tabler:table", component = "alternate-catalog" },
        },
        packs = { { id = "app:catalog_tracker_pack", title = "Tracker", ui_app = "app:catalog_tracker_ui" } },
    }
end

function M.invalid_catalog_shell()
    return {
        manifest = "app:invalid_catalog_shell_manifest",
        interface_version = 1, title = "Invalid catalog shell", attachment = "app:empty_plugin_attachment",
        ui_apps = { { id = "app:catalog_invalid_ui", title = "Invalid", icon = "tabler:table", page = "//example.com/catalog" } },
    }
end

function M.location_contributor_plugin()
    return {
        manifest = "app:location_contributor_plugin_manifest",
        interface_version = 1,
        title = "Location contributor plugin",
        attachment = "app:empty_plugin_attachment",
        types = { { id = "app:fixed_location_type", title = "Fixed location", form = "ref", target = "app.managed_location" } },
        schema = {
            template = {
                aspects = {
                    { namespace = "locations", attributes = { { code = "reference", type = "app:fixed_location_type" } } },
                },
            },
        },
    }
end

function M.seam_contributor_plugin()
    return {
        manifest = "app:seam_contributor_plugin_manifest",
        interface_version = 1,
        title = "Seam contributor plugin",
        attachment = "app:empty_plugin_attachment",
        schema = {
            template = {
                aspects = {
                    { namespace = "contributed", attributes = { { code = "text", type = "app:contributed_text_type" } } },
                },
            },
        },
    }
end

function M.dynamic_plugin()
    return {
        manifest = "app:dynamic_plugin_manifest",
        interface_version = 1,
        title = "Dynamic fields",
        settings = "app.dynamic",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { namespace = { type = "string", pattern = "^[a-z][a-z0-9_]*$" } },
            required = { "namespace" },
            additionalProperties = false,
        },
        schema = { provider = "app:dynamic_provider" },
    }
end

function M.offline_plugin()
    return {
        manifest = "app:offline_plugin_manifest",
        interface_version = 1,
        title = "Offline plugin",
        attachment = "app:empty_plugin_attachment",
        schema = { provider = "app:offline_provider" },
    }
end

function M.leaky_plugin()
    return {
        manifest = "app:leaky_plugin_manifest",
        interface_version = 1,
        title = "Leaky plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", properties = { token = { type = "string", writeOnly = true } } },
    }
end

function M.bare_plugin()
    return { manifest = "app:bare_plugin_manifest", interface_version = 1, title = "Bare plugin", attachment = "app:empty_plugin_attachment" }
end

function M.strict_plugin()
    return {
        manifest = "app:strict_plugin_manifest",
        interface_version = 1,
        title = "Strict plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = {
                endpoint = { type = "string" },
                flags = { type = "array", items = { type = "string" } },
                live = { type = "boolean" },
            },
            required = { "endpoint" },
        },
    }
end

function M.probe_numeric_category_plugin()
    return {
        manifest = "app:probe_numeric_category_plugin_manifest",
        interface_version = 1,
        title = "Probe numeric category plugin",
        category = 3,
        attachment = "app:probe_shelf_attachment",
    }
end

function M.probe_shelf_plugin()
    return {
        manifest = "app:probe_shelf_plugin_manifest",
        interface_version = 1,
        title = "Shelf",
        category = "Stock",
        settings = "app.probe_shelf",
        attachment = "app:probe_shelf_attachment",
        config_schema = {
            type = "object",
            properties = {
                location = { type = "string" },
                reorder_days = { type = "integer", minimum = 1 },
                auto_reorder = { type = "boolean" },
            },
            required = { "location" },
            additionalProperties = false,
        },
        schema = {
            template = {
                aspects = { { namespace = "shelf", attributes = { { code = "bin", type = "kickside.pim.types:text" } } } },
            },
        },
    }
end

function M.probe_fields_plugin()
    return {
        manifest = "app:probe_fields_plugin_manifest",
        interface_version = 1,
        title = "Probe fields plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", properties = { prefix = { type = "string" } }, additionalProperties = false },
        schema = { provider = "app:probe_fields_provider" },
    }
end

function M.probe_failing_plugin()
    return {
        manifest = "app:probe_failing_plugin_manifest",
        interface_version = 1,
        title = "Probe failing plugin",
        attachment = "app:empty_plugin_attachment",
        schema = { provider = "app:probe_failing_provider" },
    }
end

function M.probe_malformed_plugin()
    return {
        manifest = "app:probe_malformed_plugin_manifest",
        interface_version = 1,
        title = "Probe malformed plugin",
        attachment = "app:empty_plugin_attachment",
        schema = { provider = "app:probe_malformed_provider" },
    }
end

function M.probe_two_sources_plugin()
    return {
        manifest = "app:probe_two_sources_plugin_manifest",
        interface_version = 1,
        title = "Probe two sources plugin",
        attachment = "app:empty_plugin_attachment",
        schema = { template = { aspects = {} }, provider = "app:probe_fields_provider" },
    }
end

function M.probe_string_template_plugin()
    return {
        manifest = "app:probe_string_template_plugin_manifest",
        interface_version = 1,
        title = "Probe string template plugin",
        attachment = "app:empty_plugin_attachment",
        schema = { template = "aspects" },
    }
end

function M.probe_leaky_plugin()
    return {
        manifest = "app:probe_leaky_plugin_manifest",
        interface_version = 1,
        title = "Probe leaky plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = {
                endpoint = { type = "string" },
                auth = { type = "object", properties = { token = { type = "string", writeOnly = true } } },
            },
        },
    }
end

function M.probe_bare_plugin()
    return { manifest = "app:probe_bare_plugin_manifest", interface_version = 1, title = "Probe bare plugin", attachment = "app:empty_plugin_attachment" }
end

function M.probe_listed_plugin()
    return {
        manifest = "app:probe_listed_plugin_manifest",
        interface_version = 1,
        title = "Probe listed plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", properties = { tags = { type = "array", items = { type = "string" } } } },
    }
end

function M.probe_version_one_plugin()
    return {
        manifest = "app:probe_version_one_plugin_manifest",
        interface_version = 1,
        title = "Probe version one plugin",
        attachment = "app:empty_plugin_attachment",
    }
end

function M.probe_version_future_plugin()
    return { manifest = "app:probe_version_future_plugin_manifest", interface_version = 2, title = "Probe version future plugin" }
end

function M.probe_version_string_plugin()
    return { manifest = "app:probe_version_string_plugin_manifest", interface_version = "1", title = "Probe version string plugin" }
end

function M.probe_version_false_plugin()
    return { manifest = "app:probe_version_false_plugin_manifest", interface_version = false, title = "Probe version false plugin" }
end

function M.config_plugin()
    return {
        manifest = "app:config_plugin_manifest",
        interface_version = 1,
        title = "Config probe",
        settings = "app.config_plugin",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { location = { type = "string" }, zone_limit = { type = "integer", minimum = 1 } },
            additionalProperties = false,
        },
        schema = {
            template = {
                aspects = { { namespace = "config", attributes = { { code = "zone", type = "kickside.pim.types:text" } } } },
            },
        },
    }
end

function M.folding_plugin()
    return {
        manifest = "app:folding_plugin_manifest",
        interface_version = 1,
        title = "Folding plugin",
        attachment = "app:plugin_attachment",
        config_schema = {
            type = "object",
            properties = { fail = { type = "boolean" }, marker = { type = "string" } },
            additionalProperties = false,
        },
        projections = {
            {
                kind = "app:product_fold",
                input = "events",
                events = { "kickside.pim.events:product.created", "kickside.pim.events:product.changed" },
                worker = "app:plugin_projection_worker",
                revision = 1,
            },
        },
    }
end

function M.missing_worker_plugin()
    return {
        manifest = "app:missing_worker_plugin_manifest",
        interface_version = 1,
        title = "Missing worker plugin",
        attachment = "app:empty_plugin_attachment",
        projections = {
            {
                kind = "app:missing_fold",
                input = "events",
                events = {},
                worker = "app:absent_worker",
                revision = 1,
            },
        },
    }
end

function M.wrong_worker_plugin()
    return {
        manifest = "app:wrong_worker_plugin_manifest",
        interface_version = 1,
        title = "Wrong worker plugin",
        attachment = "app:empty_plugin_attachment",
        projections = { { kind = "app:wrong_fold", input = "events", events = {}, worker = "app:pim_call", revision = 1 } },
    }
end

function M.unknown_tool_plugin()
    return {
        manifest = "app:unknown_tool_plugin_manifest",
        interface_version = 1,
        title = "Unknown tool plugin",
        attachment = "app:empty_plugin_attachment",
        tools = { { id = "app:absent_tool", access = "read" } },
    }
end

function M.wrong_tool_plugin()
    return {
        manifest = "app:wrong_tool_plugin_manifest",
        interface_version = 1,
        title = "Wrong tool plugin",
        attachment = "app:empty_plugin_attachment",
        tools = { { id = "app:pim_call", access = "read" } },
    }
end

function M.incomplete_tool_plugin()
    return {
        manifest = "app:incomplete_tool_plugin_manifest",
        interface_version = 1,
        title = "Incomplete tool plugin",
        attachment = "app:empty_plugin_attachment",
        tools = { { id = "app:incomplete_tool", access = "read" } },
    }
end

function M.probe_unattached_plugin()
    return { manifest = "app:probe_unattached_plugin_manifest", interface_version = 1, title = "Probe unattached plugin" }
end

function M.probe_public_recursive()
    return {
        manifest = "app:probe_public_recursive_manifest",
        interface_version = 1,
        title = "Probe public recursive",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { token = { type = "string" }, nested = { ["$ref"] = "#/$defs/node" } },
            ["$defs"] = { node = { type = "object", properties = { child = { ["$ref"] = "#/$defs/node" } } } },
        },
    }
end

function M.probe_owned_plugin()
    return {
        manifest = "app:probe_owned_plugin_manifest",
        interface_version = 1,
        title = "Probe owned plugin",
        attachment = "app:empty_plugin_attachment",
        requires = { "app:probe_bare_plugin" },
        types = { { id = "app:probe_type", title = "Probe type", form = "text" } },
    }
end

function M.probe_bad_requires()
    return {
        manifest = "app:probe_bad_requires_manifest",
        interface_version = 1,
        title = "Probe bad requires",
        attachment = "app:empty_plugin_attachment",
        requires = { "a", "a" },
    }
end

function M.probe_bad_link_kinds()
    return {
        manifest = "app:probe_bad_link_kinds_manifest",
        interface_version = 1,
        title = "Probe bad link kinds",
        attachment = "app:empty_plugin_attachment",
        link_kinds = { a = "b" },
    }
end

function M.probe_secret_allof()
    return {
        manifest = "app:probe_secret_allof_manifest",
        interface_version = 1,
        title = "Probe secret allof",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", allOf = { { properties = { token = { writeOnly = true } } } } },
    }
end

function M.probe_secret_anyof()
    return {
        manifest = "app:probe_secret_anyof_manifest",
        interface_version = 1,
        title = "Probe secret anyof",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", anyOf = { { properties = { token = { format = "password" } } } } },
    }
end

function M.probe_secret_oneof()
    return {
        manifest = "app:probe_secret_oneof_manifest",
        interface_version = 1,
        title = "Probe secret oneof",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", oneOf = { { properties = { token = { writeOnly = true } } } } },
    }
end

function M.probe_secret_defs()
    return {
        manifest = "app:probe_secret_defs_manifest",
        interface_version = 1,
        title = "Probe secret defs",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", ["$defs"] = { credential = { properties = { token = { writeOnly = true } } } } },
    }
end

function M.probe_secret_definitions()
    return {
        manifest = "app:probe_secret_definitions_manifest",
        interface_version = 1,
        title = "Probe secret definitions",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", definitions = { credential = { format = "password" } } },
    }
end

function M.probe_secret_ref()
    return {
        manifest = "app:probe_secret_ref_manifest",
        interface_version = 1,
        title = "Probe secret ref",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { credential = { ["$ref"] = "#/$defs/credential" } },
            ["$defs"] = { credential = { format = "password" } },
        },
    }
end

function M.probe_secret_tuple()
    return {
        manifest = "app:probe_secret_tuple_manifest",
        interface_version = 1,
        title = "Probe secret tuple",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { credentials = { type = "array", items = { { format = "password" } } } },
        },
    }
end

function M.probe_secret_additional()
    return {
        manifest = "app:probe_secret_additional_manifest",
        interface_version = 1,
        title = "Probe secret additional",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", additionalProperties = { writeOnly = true } },
    }
end

function M.probe_secret_uri_ref()
    return {
        manifest = "app:probe_secret_uri_ref_manifest",
        interface_version = 1,
        title = "Probe secret uri ref",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { credential = { ["$ref"] = "#/credential%20schema~1~0/" } },
            ["credential schema/~"] = { [""] = { format = "password" } },
        },
    }
end

function M.probe_secret_array_ref()
    return {
        manifest = "app:probe_secret_array_ref_manifest",
        interface_version = 1,
        title = "Probe secret array ref",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { credential = { ["$ref"] = "#/schemas/0" } },
            schemas = { { writeOnly = true } },
        },
    }
end

function M.probe_secret_dependencies()
    return {
        manifest = "app:probe_secret_dependencies_manifest",
        interface_version = 1,
        title = "Probe secret dependencies",
        attachment = "app:empty_plugin_attachment",
        config_schema = { type = "object", dependencies = { credential = { properties = { token = { writeOnly = true } } } } },
    }
end

function M.probe_secret_content()
    return {
        manifest = "app:probe_secret_content_manifest",
        interface_version = 1,
        title = "Probe secret content",
        attachment = "app:empty_plugin_attachment",
        config_schema = {
            type = "object",
            properties = { payload = { type = "string", contentSchema = { properties = { token = { format = "password" } } } } },
        },
    }
end

function M.state_plugin()
    return {
        manifest = "app:state_plugin_manifest",
        interface_version = 1,
        title = "State plugin",
        attachment = "app:plugin_attachment",
        config_schema = {
            type = "object",
            properties = { fail = { type = "boolean" }, marker = { type = "string" } },
            additionalProperties = false,
        },
        projections = { { kind = "app:state_fold", input = "state", revision = 2, worker = "app:plugin_state_worker" } },
    }
end

function M.scoped_worker_plugin()
    return {
        manifest = "app:scoped_worker_plugin_manifest",
        interface_version = 1,
        title = "Scoped worker plugin",
        attachment = "app:empty_plugin_attachment",
        projections = { { kind = "app:scoped_fold", input = "state", worker = "app:scoped_plugin_worker", revision = 1 } },
    }
end

function M.malformed_projection_plugin()
    return {
        manifest = "app:malformed_projection_plugin_manifest",
        interface_version = 1,
        title = "Malformed projection plugin",
        attachment = "app:empty_plugin_attachment",
        projections = { { kind = "app:bad_fold", input = "state", worker = "func://app:plugin_state_worker", revision = 1 } },
    }
end

function M.full_schema_plugin()
    return {
        manifest = "app:full_schema_plugin_manifest",
        interface_version = 1,
        title = "Full schema plugin",
        attachment = "app:empty_plugin_attachment",
        types = { { id = "app:full_schema_code", title = "Quality stamp", form = "text", indexes = { "none", "key" },
            functions = "app:full_schema_functions", config_schema = { type = "object",
                properties = { length = { type = "integer", minimum = 1 } }, additionalProperties = false } } },
        checks = { { id = "app:full_schema_category_check", title = "Category", revision = 1 } },
        schema = {
            template = {
                aspects = {
                    {
                        namespace = "quality",
                        attributes = { { code = "stamp", type = "app:full_schema_code", index = "key", config = { length = 3 } } },
                    },
                },
            },
        },
    }
end

function M.seam_fixture()
    local code_config = { type = "object", properties = { length = { type = "integer", minimum = 1 } }, additionalProperties = false }
    local available = { type = "integer", ops = { "gt" } }
    return {
        manifest = "app:seam_fixture_manifest", interface_version = 1,
        title = "Harness types and checks", attachment = "app:empty_plugin_attachment",
        types = {
            { id = "app:code_type", title = "Code", form = "text", indexes = { "none", "key" },
                config_schema = code_config, functions = "app:code_functions" },
            { id = "app:broken_type", title = "Broken code", form = "text", functions = "app:broken_functions" },
            { id = "app:counter_type", title = "Counter", form = "counter" },
            { id = "app:banana_type", title = "Banana", form = "banana" },
            { id = "app:unaimed_type", title = "Untargeted reference", form = "ref" },
            { id = "app:probe_code_type", title = "Probe code", form = "text", indexes = { "none", "key" },
                config_schema = code_config, functions = "app:probe_code_functions" },
            { id = "app:probe_text_type", title = "Probe text", form = "text", indexes = { "none", "key" } },
            { id = "app:probe_term_type", title = "Probe term", form = "ref", target = "term" },
        },
        scopes = {
            { id = "app:stock_scope", title = "Stock by location", access = "read", filters = {
                location = { type = "text", ops = { "eq", "in" } }, available = { type = "integer", ops = { "eq", "gt", "gte" } },
            } },
            { id = "app:cost_scope", title = "Cost access", access = "write", filters = { available = available } },
            { id = "app:ghost_scope", title = "Unavailable replica", access = "read", filters = { available = available } },
            { id = "app:wrong_column_scope", title = "Shelf", access = "read", filters = { shelf = available } },
            { id = "app:probe_stock", title = "Test stock", access = "read", filters = { available = available } },
            { id = "app:probe_stock_admin", title = "Test stock administration", access = "admin", filters = { available = available } },
        },
        checks = {
            { id = "app:actor_check", title = "Actor", revision = 1 },
            { id = "app:weight_check", title = "Maximum weight", revision = 1 },
            { id = "app:status_check", title = "Status transition", revision = 1 },
            { id = "app:raising_check", title = "Raised error", revision = 1 },
            { id = "app:silent_check", title = "Missing findings", revision = 1 },
            { id = "app:scalar_check", title = "Scalar result", revision = 1 },
            { id = "app:wordless_check", title = "Missing message", revision = 1 },
            { id = "app:config_check", title = "Received configuration", revision = 1 },
            { id = "app:checks_replay_probe", title = "Replay probe", revision = 1 },
            { id = "app:outdoor_case_pack_check", title = "Case pack", revision = 1 },
            { id = "app:probe_check", title = "Check probe", revision = 1 },
        },
    }
end

function M.ok()
    return {}
end

return M
