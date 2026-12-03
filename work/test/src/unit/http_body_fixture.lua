-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = { CONTENT = { JSON = "application/json" }, STATUS = { OK = 200 } }

function M.capture(handler: () -> (), body: string?)
    local reply = {}
    local err = body == nil and errors.new({ kind = errors.TIMEOUT, message = "request body timed out",
        details = { code = "body_read_timeout" } }) or nil
    M.request = function()
        return { body = function() return body, err end }
    end
    M.response = function()
        return {
            set_content_type = function() end,
            set_status = function(_, value) reply.status = value end,
            write_json = function(_, value) reply.body = value end,
        }
    end
    handler()
    return reply
end

return M
