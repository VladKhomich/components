-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local waiters = require("waiters")
local threads = require("threads")
local M = {}

local commit: (() -> ())? = nil

function M.before_receive(fn: () -> ())
    commit = fn
end

function M.begin_wait(id: string, seq: integer, timeout_ms: integer): (table?, error?)
    assert(id == threads.cursor_id(), "wait must use the cursor resolved by the Threads contract")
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
