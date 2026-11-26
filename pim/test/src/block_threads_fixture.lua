-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local threads = require("threads")
local types = require("types")
local M = {}

local lookup = false
local id: string? = nil

M.open = threads.open

function M.get_projection_cursor(client: types.ThreadsClient, address: types.ProjectionAddress): (types.ProjectionCursor?, error?)
    lookup = true
    local result, err = threads.get_projection_cursor(client, address)
    if result then id = result.cursor.id end
    return result, err
end

function M.looked_up(): boolean return lookup end
function M.cursor_id(): string? return id end

return M
