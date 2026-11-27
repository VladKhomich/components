-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local component = require("component")
local contract = require("contract")
local store = require("store")

local PLUGIN = "example.third.binding:plugin"

local function run(request: { catalog_id: string, sku: string })
    local catalog_id = request.catalog_id
    local _, access_err = component.validate_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local state, context_err = catalog:plugin_context({ catalog_id = catalog_id, plugin = PLUGIN })
    if context_err or not state then return nil, context_err end
    local attachment = state.attachment_id
    if not attachment or state.lifecycle.state ~= "ready" then
        return nil, errors.new({ kind = errors.CONFLICT, message = "Inspection attachment is unavailable.",
            details = { code = "inspection_attachment_unavailable" } })
    end
    local item, get_err = catalog:get({ catalog_id = catalog_id, product = { sku = request.sku } })
    if get_err or not item then return nil, get_err end

    local product = item.product
    local _, write_err = store.with_db(function(db)
        return store.record(db, catalog_id, attachment, product.product_id, product.sku)
    end)
    if write_err then return nil, write_err end

    local definition, err = contract.get("kickside.core:threads")
    if err or not definition then return nil, err end
    local threads, open_err = definition:open()
    if open_err or not threads then return nil, open_err end
    local _, publish_err = threads:append_event({ thread_id = attachment, event = {
        type = "example.third.events:sample.recorded", role = "system", body = { product_id = product.product_id },
        external = { external_source = PLUGIN, external_id = attachment .. ":" .. product.product_id },
    } })
    if publish_err then return nil, publish_err end
    return { recorded = true }, nil
end

return { run = run }
