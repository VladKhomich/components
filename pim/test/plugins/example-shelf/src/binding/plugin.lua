-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe()
    return {
        interface_version = 1,
        title = "Shelf example",
        manifest = "example.shelf.binding:plugin_manifest",
        attachment = "example.shelf.binding:attachment",
        config_schema = { type = "object", additionalProperties = false },
        schema = { template = { aspects = { { namespace = "shelf", attributes = {
            { code = "bin", type = "example.shelf.binding:bin", index = "key" },
            { code = "location", type = "example.shelf.binding:location_ref" },
        } } } } },
        types = {
            { id = "example.shelf.binding:bin", title = "Shelf bin", form = "text",
                indexes = { "none", "key" }, functions = "example.shelf.binding:bin_type" },
            { id = "example.shelf.binding:location_ref", title = "Shelf location", form = "link",
                target = "shelf.location" },
        },
        checks = { { id = "example.shelf.binding:bin_check", title = "Product has a bin", revision = 1 } },
        scopes = { { id = "example.shelf.binding:stocked", title = "Shelved products", access = "read",
            filters = { bin = { type = "text", ops = { "eq" } } } } },
        link_kinds = { { kind = "shelf.location", title = "Shelf location", binding = "example.shelf.binding:location" } },
        projections = { { kind = "example.shelf.binding:stock", input = "state", revision = 1, worker = "example.shelf.binding:stock_worker" } },
        tools = { { id = "example.shelf.traits:stocked_products", access = "read" } },
        placements = { { slot = "panel", tag = "example-shelf-panel", title = "Shelf location", access = "read", target = "product" } },
    }
end

return { describe = describe, validate_config = function() return {} end }
