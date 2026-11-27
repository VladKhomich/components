-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")

local function run(request: { catalog_id: string, bin: string })
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local _, context_err = catalog:plugin_context({ catalog_id = request.catalog_id, plugin = "example.shelf.binding:plugin" })
    if context_err then return nil, context_err end
    local page, err = catalog:query({ catalog_id = request.catalog_id,
        scopes = { { id = "example.shelf.binding:stocked", where = { bin = { eq = request.bin } } } } })
    if err or not page then return nil, err end
    return { items = page.items }, nil
end

return { run = run }
