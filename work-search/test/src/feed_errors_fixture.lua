-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")

type Transaction = table
type Executor = Transaction
local M = { Transaction = Transaction, Executor = Executor }

function M.reset(loaded: types.State?, held: types.State?)
    M.loaded, M.held, M.feed_calls = loaded, held, 0
end

function M.board(): (any, error?)
    return {
        get_schema = function()
            return { generation = 1, declaration = { scopes = { "kickside.work.search:key" } } }, nil
        end,
        plugin_feed = function(_self: any, request: any)
            M.feed_calls = M.feed_calls + 1
            return { generation = 1, attachment_id = request.attachment_id, changes = {}, done = true }, nil
        end,
    }, nil
end

function M.with_db<T>(read: (Executor) -> (T?, error?)): (T?, error?)
    return read({})
end

function M.with_tx<T>(run: (Transaction, boolean) -> (T?, error?)): (T?, error?)
    return run({}, true)
end

function M.load(_db: Executor, _attachment: string): (types.State?, error?)
    return M.loaded, nil
end

function M.lock_state(_tx: Transaction, _attachment: string, _board: string): (types.State?, error?)
    return M.held, nil
end

return M
