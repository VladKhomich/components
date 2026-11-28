-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local events = require("events")
local ctx = require("ctx")
local M = {}

local function open(): sql.DB
    local db = assert(sql.get("app:db"))
    return db
end

function M.hold(board_id: string)
    local db = open()
    assert(db:execute("INSERT INTO work_test_reindex_gate (board_id) VALUES ($1)", { board_id }))
    db:release()
end

function M.release()
    local db = open()
    local released = assert(db:query("DELETE FROM work_test_reindex_gate RETURNING board_id", {}))
    db:release()
    for _, row in ipairs(released) do
        assert(events.send("work.fixture.reindex", row.board_id, row.board_id))
    end
end

function M.wait(board_id: string): error?
    if type(ctx.get("job_id")) ~= "string" then return nil end
    local notice = assert(events.subscribe("work.fixture.reindex", board_id))
    local inbox = notice:channel()
    while true do
        local db = open()
        local rows, err = db:query("SELECT board_id FROM work_test_reindex_gate WHERE board_id=$1", { board_id })
        db:release()
        if err or not rows or not rows[1] then
            notice:close()
            return err
        end
        assert(inbox:receive())
    end
end

return M
