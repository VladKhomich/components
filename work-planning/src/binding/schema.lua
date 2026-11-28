-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local fragment = require("fragment")

local function resolve(input: types.SchemaRequest): (types.SchemaResult?, error?)
    local built, err = fragment.build(input.config)
    if not built then return nil, err end
    return { fragment = built }, nil
end

return { resolve = resolve }
