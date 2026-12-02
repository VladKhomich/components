-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Dispatch",
        manifest = "example.dispatch:custody",
        attachment = "example.dispatch:attachment",
        attachment_actor = "system:example.dispatch.writer",
        config_schema = { type = "object", additionalProperties = false,
            properties = { code = { type = "string", minLength = 1, maxLength = 64 } }, required = { "code" },
        },
        capabilities = {
            schema = { provider = "example.dispatch:schema" },
            guards = { { id = "example.dispatch:has_code", reads = { "dispatch_code" } } },
            operands = { "example.dispatch:code" },
            scopes = { { id = "example.dispatch:by_code", reads = { "dispatch_code" },
                filters = { code = { type = "text", ops = { "eq" } } } } },
            search_resolvers = { { id = "example.dispatch:search", reads = { "dispatch_code" } } },
            preparers = { { id = "example.dispatch:prepare" } },
            projections = { { kind = "example.dispatch:delivery", input = "state", worker = "example.dispatch.jobs:feed" } },
            field_types = { { id = "example.dispatch:dispatch_code", form = "text", indexes = { "key" } } },
            tools = { { id = "example.dispatch.traits:normalize_code", access = "read" } },
            ui_apps = { { id = "example.dispatch:app", title = "Dispatch", icon = "tabler:truck",
                component = "example-dispatch-board" } },
            packs = { { id = "example.dispatch:pack", title = "Dispatch", icon = "tabler:truck", version = "1.0.0",
                description = "A board for dispatching parcels.",
                data = {
                    schema = {
                        fields = { { code = "title", form = "text" } },
                        item_types = { { id = "task", process = "delivery", fields = { "title" } } },
                        processes = { { id = "delivery", initial = "open",
                            states = { { id = "open", category = "started" } } } },
                    },
                    views = {}, automations = {}, traits = {}, requires = {}, starter = { items = {}, default = false },
                },
            } },
        },
        placements = { { id = "example.dispatch:badge", kind = "card", title = "Dispatch",
            tag = "example-dispatch-badge", type_ref = "task" } },
    }
end

local function validate_config(): boolean return true end

local function resolve(): { [string]: unknown }
    return { fragment = {
        fields = { { code = "dispatch_code", type = "example.dispatch:dispatch_code", index = "key" } },
        item_types = { { id = "task", fields = { "dispatch_code" } } },
    } }
end

return { describe = describe, validate_config = validate_config, resolve = resolve }
