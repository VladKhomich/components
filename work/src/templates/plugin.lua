-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local function describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Work Templates",
        description = "Saves reusable item presets so people can create common items in one step.",
        icon = "tabler:template",
        category = "Templates",
        attachment = "kickside.work.templates:attachment",
        manifest = "kickside.work.templates:attachment_manifest",
        capabilities = {
            tools = {
                { id = "kickside.work.templates:tool_list", access = "read" },
                { id = "kickside.work.templates:tool_publish", access = "write" },
                { id = "kickside.work.templates:tool_archive", access = "write" },
                { id = "kickside.work.templates:tool_instantiate", access = "write" },
            },
        },
    }
end

local function validate_config(): boolean
    return true
end

return { describe = describe, validate_config = validate_config }
