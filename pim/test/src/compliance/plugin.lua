-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe()
    return {
        interface_version = 1,
        title = "Supplier compliance",
        description = "Tracks supplier certificates and makes approved inventory searchable.",
        settings = "app.compliance",
        manifest = "app.compliance:plugin_manifest",
        attachment = "app.compliance:attachment",
        seams = { "compliance.supplier" },
        link_kinds = { { kind = "compliance.supplier", title = "Supplier", binding = "app.compliance:supplier" } },
        ui_apps = { { id = "app.compliance:catalog_ui", title = "Supplier compliance", icon = "tabler:shield-check",
            component = "pim-test-compliance" } },
        packs = { { id = "app.compliance:described_pack", title = "Supplier compliance", ui_app = "app.compliance:catalog_ui" } },
        placements = {
            { slot = "panel", tag = "pim-test-compliance", title = "Supplier compliance", target = "product", access = "read", order = 50 },
            { slot = "editor", tag = "pim-test-compliance-certificate", title = "Certificate editor", type_ref = "app.compliance:certificate", access = "write" },
            { slot = "link", tag = "pim-test-compliance-supplier", title = "Supplier", kind = "compliance.supplier", access = "read" },
            { slot = "column", tag = "pim-test-compliance-region", title = "Certificate region", aspects = { "compliance" }, access = "read", order = 50 },
            { slot = "action", tag = "pim-test-compliance-audit", title = "Audit certificates", target = "catalog", access = "admin", order = 50 },
        },
        scopes = { { id = "app.compliance:approved", title = "Supplier approved", access = "read",
            filters = { region = { type = "text", ops = { "eq", "in" } } } } },
        types = { { id = "app.compliance:certificate", title = "Supplier certificate", form = "text",
            indexes = { "none", "key" }, functions = "app.compliance:certificate_functions" } },
        checks = { { id = "app.compliance:check", title = "Supplier approval", revision = 1 } },
        tools = { { id = "app.compliance:approved_items", access = "read" } },
        config_schema = {
            type = "object",
            required = { "region" },
            additionalProperties = false,
            properties = { region = { type = "string", minLength = 2 }, crash = { type = "boolean" } },
        },
        schema = { provider = "app.compliance:schema" },
        projections = {
            {
                kind = "app.compliance:events",
                input = "events",
                revision = 1,
                events = { "kickside.pim.events:product.created", "kickside.pim.events:product.changed" },
                worker = "app.compliance:event_worker",
            },
            {
                kind = "app.compliance:replica",
                input = "state",
                revision = 1,
                worker = "app.compliance:state_worker",
            },
        },
    }
end

local function ok()
    return {}
end

return { describe = describe, ok = ok }
