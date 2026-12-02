-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

local function describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Work Search",
        description = "Lets people find items by key, title or description.",
        icon = "tabler:search",
        category = "Search",
        attachment = "kickside.work.search:attachment",
        manifest = "kickside.work.search:attachment_manifest",
        placements = { {
            id = "kickside.work.search:search_panel",
            kind = "panel",
            target = "board:search",
            title = "Search",
            tag = "kickside-work-search-panel",
            access = "read",
            order = 90,
        } },
        capabilities = {
            search_resolvers = {
                { id = "kickside.work.search:text", reads = { "title", "description" }, projection = "kickside.work.search:items" },
                { id = "kickside.work.search:key", projection = "kickside.work.search:items" },
            },
            projections = {
                {
                    kind = "kickside.work.search:items",
                    input = "state",
                    worker = "kickside.work.search.command:feed",
                    revision = 2,
                },
            },
        },
    }
end

local function validate_config(): boolean
    return true
end

local attachment = require("attachment")

return { describe = describe, validate_config = validate_config, attached = attachment.attached, detached = attachment.detached }
