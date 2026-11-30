-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local time = require("time")
local channel = require("channel")
local process = require("process")
local domain = require("domain")
local M = {}

local function interrupted(message: string, code: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message, details = { code = code } })
end

local function key(board_id: string, gate: string): string
    return "work.fixture.operation." .. gate .. "." .. board_id
end

local function signal(name: string)
    local pid, err = process.registry.lookup(name, process.registry.LOCAL)
    assert(not err or errors.is(err, errors.NOT_FOUND), tostring(err))
    if pid then assert(process.send(pid, name)) end
end

function M.arrived()
    signal("work.fixture.realtime")
end

function M.released(board_id: string, gate: string)
    signal(key(board_id, gate))
end

function M.wait_for_release(board_id: string, gate: string): boolean
    local name = key(board_id, gate)
    local inbox = assert(process.listen(name))
    assert(process.registry.register(name))
    local deadline = time.after("60s")
    local ready = false
    repeat
        local db = assert(sql.get("app:db"))
        local rows = assert(db:query("SELECT released FROM " .. gate .. " WHERE board_id = $1", { board_id }))
        db:release()
        ready = tonumber(rows[1].released) == 1
        if ready then break end
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
    until ready
    assert(process.registry.unregister(name))
    process.unlisten(inbox)
    return ready
end

function M.before_progress(board_id: string, event: domain.Event): error?
    if (event.body.processed or 0) == 0 then return nil end
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("UPDATE work_bulk_progress_gate SET arrived = 1 WHERE board_id = $1 AND arrived = 0 RETURNING board_id", { board_id }))
    db:release()
    if rows[1] then
        M.arrived()
        if not M.wait_for_release(board_id, "work_bulk_progress_gate") then
            return interrupted("bulk progress waits for its test release", "bulk_progress_gate_timeout")
        end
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
    M.arrived()
    local mode = tonumber(rows[1].interrupt)
    if mode ~= 1 and not M.wait_for_release(board_id, "work_bulk_page_gate") then
        return interrupted("bulk page waits for its test release", "bulk_page_gate_timeout")
    end
    if mode ~= 0 then
        return interrupted("bulk page is interrupted after its accepted chunk", "bulk_page_interrupted")
    end
    return nil
end

return M
