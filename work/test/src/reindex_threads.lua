-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local time = require("time")
local threads = require("threads")
local domain = require("domain")
local M = {}

local function open(): sql.DB
    local db = assert(sql.get("app:db"))
    assert(db:execute("CREATE TABLE IF NOT EXISTS work_test_reindex_gate (board_id TEXT PRIMARY KEY)", {}))
    return db
end

function M.hold(board_id: string)
    local db = open()
    assert(db:execute("INSERT INTO work_test_reindex_gate (board_id) VALUES ($1)", { board_id }))
    db:release()
end

function M.release()
    local db = open()
    assert(db:execute("DELETE FROM work_test_reindex_gate", {}))
    db:release()
end

function M.catch_up(client: domain.ThreadClient, board_id: string, kind: string, deadline: domain.Deadline, max_ticks: integer): (domain.CatchUp?, error?)
    local caught, catch_err = threads.catch_up(client, board_id, kind, deadline, max_ticks)
    if catch_err or not caught or not caught.done then return caught, catch_err end
    while true do
        local db = open()
        local rows, err = db:query("SELECT board_id FROM work_test_reindex_gate WHERE board_id=$1", { board_id })
        db:release()
        if err then return nil, err end
        if not rows or not rows[1] then break end
        time.sleep("10ms")
    end
    return caught, nil
end

return M
