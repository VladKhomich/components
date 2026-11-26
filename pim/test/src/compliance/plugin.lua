-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe()
    return {
        interface_version = 1,
        title = "Supplier compliance",
        description = "Tracks supplier certificates and makes approved inventory searchable.",
        settings = "app.compliance",
        manifest = "app.compliance:plugin_manifest",
        attachment = "app.compliance:attachment",
        seams = {
            "app.compliance:certificate",
            "app.compliance:approved",
            "app.compliance:check",
            "compliance.supplier",
        },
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
