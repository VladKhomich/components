-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local security = require("security")
local consts = require("consts")

local function authorize(input: { component_id: string }): (boolean?, error?)
    return security.can("component.runtime_meta.write", input.component_id, { impl_id = consts.CATALOG_IMPL })
end

return { authorize = authorize }
