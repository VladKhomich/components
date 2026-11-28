-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe(): { [string]: unknown }
    return { manifest = "app:discovery_custody", attachment = "app:work_attachment",
        title = "Discovery fixture", interface_version = 1,
        config_schema = { type = "object", properties = { mode = { type = "string" } }, additionalProperties = false },
        capabilities = { tools = {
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

return { describe = describe, validate_config = validate_config }
