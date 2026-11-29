-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}

function M.describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Example Shelf",
        manifest = "example.shelf:custody",
        attachment = "example.shelf:attachment",
        config_schema = { type = "object", additionalProperties = false },
        capabilities = {
            schema = { provider = "example.shelf:schema" },
            guards = { { id = "example.shelf:require_label", reads = { "shelf_label" } } },
            scopes = { { id = "example.shelf:shelved", access = "admin", projection = "example.shelf:membership" } },
            projections = { { kind = "example.shelf:membership", input = "state", worker = "example.shelf.jobs:feed" } },
            tools = { { id = "example.shelf.traits:suggest_label", access = "read" } },
        },
        placements = { { id = "example.shelf:badge", kind = "card", title = "Shelf label",
            tag = "example-shelf-badge", type_ref = "task",
            summary = { method = "POST", path = "/work/boards/{board}/shelf/summary" } } },
    }
end

function M.validate_config(): boolean
    return true
end

function M.resolve(): { [string]: unknown }
    return { fragment = {
        fields = { { code = "shelf_label", form = "text" } },
        item_types = { { id = "task", fields = { "shelf_label" } } },
    } }
end

return M
