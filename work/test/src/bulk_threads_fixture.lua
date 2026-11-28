-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local time = require("time")
local domain = require("domain")
local M = {}

local function interrupted(message: string, code: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message, details = { code = code } })
end

local function wait_for_release(board_id: string, statement: string): boolean
    for _ = 1, 600 do
        local db = assert(sql.get("app:db"))
        local rows = assert(db:query(statement, { board_id }))
        db:release()
        if tonumber(rows[1].released) == 1 then return true end
        time.sleep("100ms")
    end
    return false
end

function M.before_progress(board_id: string, event: domain.Event): error?
    if (event.body.processed or 0) == 0 then return nil end
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("UPDATE work_bulk_progress_gate SET arrived = 1 WHERE board_id = $1 AND arrived = 0 RETURNING board_id", { board_id }))
    db:release()
    if rows[1] and not wait_for_release(board_id, "SELECT released FROM work_bulk_progress_gate WHERE board_id = $1") then
        return interrupted("bulk progress waits for its test release", "bulk_progress_gate_timeout")
    end
    return nil
end

function M.after_progress(board_id: string, event: domain.Event)
    local db = assert(sql.get("app:db"))
    assert(db:execute([[UPDATE work_deferred_gate SET released = 0
        WHERE board_id = $1 AND stop_after > 0 AND stop_after * 200 <= $2]], { board_id, event.body.processed }))
    db:release()
end

function M.record_page_seq(board_id: string, seq: integer)
    local db = assert(sql.get("app:db"))
    assert(db:execute("UPDATE work_bulk_page_gate SET seq = $1 WHERE board_id = $2 AND arrived = 0", { seq, board_id }))
    db:release()
end

function M.after_cover(board_id: string, seq: integer): error?
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query([[UPDATE work_bulk_page_gate SET arrived = 1
        WHERE board_id = $1 AND seq = $2 AND arrived = 0 RETURNING interrupt]], { board_id, seq }))
    db:release()
    if not rows[1] then return nil end
    local mode = tonumber(rows[1].interrupt)
    if mode ~= 1 and not wait_for_release(board_id, "SELECT released FROM work_bulk_page_gate WHERE board_id = $1") then
        return interrupted("bulk page waits for its test release", "bulk_page_gate_timeout")
    end
    if mode ~= 0 then
        return interrupted("bulk page is interrupted after its accepted chunk", "bulk_page_interrupted")
    end
    return nil
end

return M
