-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local waiters = require("waiters")
local threads = require("threads")
local types = require("types")
local M = {}

local commit: (() -> ())? = nil
local cursor_id: string? = nil
local looked_up = false

M.open = threads.open

function M.get_projection_cursor(client: types.ThreadsClient, address: types.ProjectionAddress): (types.ProjectionCursor?, error?)
    looked_up = true
    local result, err = threads.get_projection_cursor(client, address)
    if result then cursor_id = result.cursor.id end
    return result, err
end

function M.looked_up(): boolean
    return looked_up
end

function M.before_receive(fn: () -> ())
    commit = fn
end

function M.begin_wait(id: string, seq: integer, timeout_ms: integer): (table?, error?)
    assert(cursor_id and id == cursor_id, "wait must use the cursor resolved by the Threads contract")
    return waiters.begin_wait(id, seq, timeout_ms)
end
M.close_wait = waiters.close_wait

function M.wait_until_reached(waiter: table): (table?, boolean, error?)
    local write = commit
    if write then
        commit = nil
        write()
    end
    return waiters.wait_until_reached(waiter)
end

return M
