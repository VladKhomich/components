-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local threads = require("threads")
local types = require("types")
local M = {}

local lookups = 0
local id: string? = nil

function M.open(): (types.ThreadsClient?, error?)
    local client, open_err = threads.open()
    if open_err or not client then return nil, open_err end
    return {
        get_projection_cursor = function(_, address: types.ProjectionAddress): (types.ProjectionCursor?, error?)
            lookups = lookups + 1
            local result, err = client:get_projection_cursor(address)
            if result then id = result.cursor.id end
            return result, err
        end,
    } :: types.ThreadsClient, nil
end

function M.lookup_count(): integer return lookups end
function M.cursor_id(): string? return id end

return M
