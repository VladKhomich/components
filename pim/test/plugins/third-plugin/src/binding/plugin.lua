-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

local function describe()
    return {
        interface_version = 1,
        title = "Inspection example",
        manifest = "example.third.binding:manifest",
        attachment = "example.third.binding:attachment",
        settings = "example.third",
        config_schema = { type = "object", properties = { label = { type = "string", minLength = 1 } }, additionalProperties = false },
        schema = { provider = "example.third.binding:schema" },
        types = {
            { id = "example.third.binding:code", title = "Inspection code", form = "text",
                functions = "example.third.binding:code_type" },
            { id = "example.third.binding:label", title = "Inspection label", form = "text" },
            { id = "example.third.binding:site_ref", title = "Inspection site", form = "ref", target = "inspection.site" },
        },
        checks = { { id = "example.third.binding:code_check", title = "Inspection code is present", revision = 1 } },
        scopes = { { id = "example.third.binding:sampled", title = "Sampled products", access = "read",
            filters = { sku = { type = "text", ops = { "eq" } } } } },
        link_kinds = { { kind = "inspection.site", title = "Inspection site", binding = "example.third.binding:site" } },
        projections = {
            { kind = "example.third.binding:samples", worker = "example.third.binding:sample_worker", input = "events",
                revision = 1, events = { "example.third.events:sample.recorded" } },
            { kind = "example.third.binding:feed", worker = "example.third.binding:feed_worker", input = "state", revision = 1 },
        },
        tools = {
            { id = "example.third.traits:sampled_products", access = "read" },
            { id = "example.third.traits:record_sample", access = "write" },
        },
        ui_apps = { { id = "example.third.binding:catalog_app", title = "Inspection", icon = "tabler:clipboard-check",
            component = "example-inspection" } },
        packs = { { id = "example.third.binding:inspection_pack", title = "Inspection pack", ui_app = "example.third.binding:catalog_app" } },
        placements = { { slot = "panel", tag = "example-inspection", title = "Inspection", access = "read", target = "product" } },
    }
end

local function validate_config(input: { config: { label: string? } }): ({}?, error?)
    if input.config.label == "blocked" then
        return nil, errors.new({ kind = errors.INVALID, message = "The inspection label is reserved.",
            details = { code = "plugin_config_invalid", field = "label" } })
    end
    return {}, nil
end

local function resolve_schema(input: types.ProviderRequest): types.ProviderResult
    local label = input.config.label
    return { version = "1:" .. tostring(label), fragment = { aspects = { { namespace = "inspection", attributes = {
        { code = "code", type = "example.third.binding:code" },
        { code = "site", type = "example.third.binding:site_ref" },
        { code = "label", type = "example.third.binding:label", default = label },
    } } } } }
end

local function resolve_site(input: { ids: { string } })
    local ids = {}
    for _, id in ipairs(input.ids) do
        if id == "lab" then ids[#ids + 1] = id end
    end
    return { ids = ids }
end

local function describe_site(input: { ids: { string } })
    local targets = {}
    for _, id in ipairs(input.ids) do
        if id == "lab" then targets[id] = { label = "Inspection lab" } end
    end
    return { targets = targets }
end

return { describe = describe, validate_config = validate_config, resolve_schema = resolve_schema,
    resolve_site = resolve_site, describe_site = describe_site }
