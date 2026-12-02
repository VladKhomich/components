-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local attachment_command = require("attachment_command")

local function delete(): ({ success: boolean }?, error?)
    local attachment = ctx.get("component_id") :: string
    local done, cleanup_err = attachment_command.teardown(attachment)
    if cleanup_err then return nil, cleanup_err end
    if not done then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "search attachment cleanup has another page",
            details = { code = "cleanup_pending", cleanup_pending = true, needs_continue = true } })
    end
    return { success = true }, nil
end

return { delete = delete }
