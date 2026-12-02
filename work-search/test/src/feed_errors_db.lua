-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local json = require("json")
local sql = require("sql")
local types = require("types")

type Transaction = sql.Transaction
type Executor = sql.DB | Transaction
local M = { Transaction = Transaction, Executor = Executor }

local function executor(state: types.State?): any
    return { query = function()
        if not state then return {}, nil end
        local encoded, err = json.encode(state)
        if err then return nil, err end
        return { { board_id = "board", state = encoded } }, nil
    end }
end

function M.with_db<T>(read: (Executor) -> (T?, error?)): (T?, error?)
    return read(executor(fixture.loaded))
end

function M.with_tx<T>(run: (Transaction, boolean) -> (T?, error?)): (T?, error?)
    return run(executor(fixture.held), true)
end

return M
