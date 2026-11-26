-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local threads = require("threads")
local types = require("types")
local M = {}

local lookups = 0
local id: string? = nil

M.open = threads.open

function M.get_projection_cursor(client: types.ThreadsClient, address: types.ProjectionAddress): (types.ProjectionCursor?, error?)
    lookups = lookups + 1
    local result, err = threads.get_projection_cursor(client, address)
    if result then id = result.cursor.id end
    return result, err
end

function M.lookup_count(): integer return lookups end
function M.cursor_id(): string? return id end

return M
