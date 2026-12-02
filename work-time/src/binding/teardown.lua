-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachment = require("attachment")
local ctx = require("ctx")

local function delete(): ({ success: boolean }?, error?)
    local complete, err = attachment.teardown(ctx.get("component_id") :: string)
    if err then return nil, err end
    if not complete then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "Work Time attachment cleanup has another page",
            details = { cleanup_pending = true, needs_continue = true } })
    end
    return { success = true }, nil
end

return { delete = delete }
