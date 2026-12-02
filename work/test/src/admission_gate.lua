-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local channel = require("channel")
local time = require("time")
local funcs = require("funcs")
local gates = require("gates")
local M = {}

local TABLE = "work_admission_gate"

function M.arm(board_id: string, principal: string, mask: integer)
    local db = assert(sql.get("app:db"))
    assert(db:execute([[INSERT INTO work_admission_gate (board_id, principal, mask, arrived, released)
        VALUES ($1, $2, $3, 0, 0)]], { board_id, principal, mask }))
    db:release()
end

function M.arrived(board_id: string): boolean
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT arrived FROM work_admission_gate WHERE board_id = $1", { board_id }))
    db:release()
    return rows[1] ~= nil and tonumber(rows[1].arrived) == 1
end

function M.finish(board_id: string, pending: funcs.Future): (unknown, error?)
    local db = assert(sql.get("app:db"))
    assert(db:execute("UPDATE work_admission_gate SET released = 1 WHERE board_id = $1", { board_id }))
    db:release()
    local _, notify_err = gates.released(board_id, TABLE)
    if notify_err then return nil, notify_err end
    local deadline = time.after("60s")
    local ready = channel.select({ pending:response():case_receive(), deadline:case_receive() })
    assert(ready.channel ~= deadline, "admitted request did not settle")
    local payload, err = pending:result()
    return payload, err
end

function M.block(board_id: string, principal: string, mask: integer): error?
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query([[UPDATE work_admission_gate SET arrived = 1
        WHERE board_id = $1 AND principal = $2 AND mask = $3 AND arrived = 0 AND released = 0
        RETURNING board_id]], { board_id, principal, mask }))
    db:release()
    if not rows[1] then return nil end
    gates.arrived()
    local released, err = gates.wait_for_release(board_id, TABLE)
    if err then return err end
    if not released then
        return errors.new({ kind = errors.TIMEOUT, message = "fixture admission was not released",
            details = { code = "fixture_admission_timeout" } })
    end
    return nil
end

return M
