-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}

function M.get(_id: string): (any?, error?)
    if M.get_error then return nil, M.get_error end
    return {
        open = function(): (any?, error?)
            if M.open_error then return nil, M.open_error end
            return {
                fields = function()
                    return { original = "time_original_minutes", remaining = "time_remaining_minutes" }, nil
                end,
            }, nil
        end,
    }, nil
end

return M
