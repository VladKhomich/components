-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")

return { run = function(request: { catalog_id: string, sku: string })
    local catalog, err = client.open()
    if err or not catalog then return nil, err end
    return catalog:query({ catalog_id = request.catalog_id,
        scopes = { { id = "example.third.binding:sampled", where = { sku = { eq = request.sku } } } } })
end }
