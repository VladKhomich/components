-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe(): { [string]: unknown }
    return { manifest = "app:discovery_custody", attachment = "app:work_attachment",
        title = "Discovery fixture", interface_version = 1,
        config_schema = { type = "object", properties = { mode = { type = "string" } }, additionalProperties = false },
        placements = {
            { id = "app:discovery_badge", kind = "card", title = "Discovery badge", tag = "discovery-badge",
                summary = { method = "POST", path = "/work/boards/{board}/discovery/summary" } },
            { id = "app:discovery_scope", kind = "filter", title = "Work scope", target = "scope:app:work_scope" },
        },
        capabilities = { field_types = { { id = "app:discovery_score", form = "int", title = "Discovery score", indexes = { "number" } } }, tools = {
            { id = "app:trait_plugin_read", access = "read" },
            { id = "app:trait_plugin_write", access = "write" },
            { id = "app:unshipped_discovery_tool", access = "read" },
        } } }
end

local function validate_config(config: { [string]: unknown }): (boolean?, error?)
    if config.mode == "forbidden" then
        return nil, errors.new({ kind = errors.INVALID, message = "That mode is not supported",
            details = { code = "discovery_mode_invalid" } })
    end
    return true, nil
end

local function unjoined(): { [string]: unknown }
    local plugin = describe()
    plugin.capabilities = nil
    return plugin
end

local function foreign(): { [string]: unknown }
    local plugin = describe()
    plugin.capabilities = { field_types = { { id = "another.plugin:score", form = "int", title = "Foreign score" } } }
    return plugin
end

return { describe = describe, validate_config = validate_config, unjoined = unjoined, foreign = foreign }
