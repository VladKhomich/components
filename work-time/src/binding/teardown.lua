-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachment = require("attachment")
local ctx = require("ctx")

local function delete(): ({ success: boolean }?, error?)
    local _, err = attachment.retire(ctx.get("component_id") :: string)
    if err then return nil, err end
    return { success = true }, nil
end

return { delete = delete }
