-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local process = require("process")
local ctx = require("ctx")
local M = {}
local REBUILD_JOBS = { ["kickside.work.jobs:reindex"] = true, ["kickside.work.jobs:recompute"] = true }

local function listener(board_id: string, job_type: string): string
    return "work.fixture.reindex." .. board_id .. "." .. job_type
end

local function open(): sql.DB
    local db = assert(sql.get("app:db"))
    return db
end

function M.hold(board_id: string, refuse: boolean?)
    local db = open()
    assert(db:execute("INSERT INTO work_test_reindex_gate (board_id, refuse) VALUES ($1, $2)", { board_id, refuse and 1 or 0 }))
    db:release()
end

local function notify(board_id: string)
    for job_type in pairs(REBUILD_JOBS) do
        local name = listener(board_id, job_type)
        local pid, err = process.registry.lookup(name, process.registry.LOCAL)
        assert(not err or errors.is(err, errors.NOT_FOUND), tostring(err))
        if pid then assert(process.send(pid, name)) end
    end
end

function M.refuse(board_id: string)
    local db = open()
    assert(db:execute("UPDATE work_test_reindex_gate SET refuse = 1 WHERE board_id = $1", { board_id }))
    db:release()
    notify(board_id)
end

function M.release()
    local db = open()
    local released = assert(db:query("DELETE FROM work_test_reindex_gate RETURNING board_id", {}))
    db:release()
    for _, row in ipairs(released) do notify(row.board_id) end
end

function M.wait(board_id: string): error?
    local job_type = ctx.get("job_type")
    if type(job_type) ~= "string" or not REBUILD_JOBS[job_type] then return nil end
    local name = listener(board_id, job_type)
    local inbox = assert(process.listen(name))
    assert(process.registry.register(name))
    while true do
        local db = open()
        local rows, err = db:query("SELECT refuse FROM work_test_reindex_gate WHERE board_id=$1", { board_id })
        db:release()
        if rows and rows[1] and tonumber(rows[1].refuse) == 1 then
            err = errors.new({ kind = errors.INVALID, retryable = false,
                message = "fixture refused index backfill", details = { code = "fixture_reindex_refused" } })
        end
        if err or not rows or not rows[1] then
            assert(process.registry.unregister(name))
            process.unlisten(inbox)
            return err
        end
        local _, open = inbox:receive()
        assert(open, "rebuild gate mailbox closed")
    end
end

return M
