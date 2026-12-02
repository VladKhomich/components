-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local time = require("time")
local channel = require("channel")
local pg = require("pg")
local process = require("process")
local domain = require("domain")
local M = {}
local SCOPE = "app:fixture_gate_scope"

local function interrupted(message: string, code: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = message, details = { code = code } })
end

function M.arrived()
    local name = "work.fixture.realtime"
    local pid, err = process.registry.lookup(name, process.registry.LOCAL)
    assert(not err or errors.is(err, errors.NOT_FOUND), tostring(err))
    if pid then assert(process.send(pid, name)) end
end

function M.released(board_id: string, gate: string): (boolean?, error?)
    local name = "work.fixture.operation." .. gate .. "." .. board_id
    local scope, open_err = pg.open(SCOPE)
    if not scope then return nil, open_err end
    local pids, err = scope:get_local_members(name)
    scope:release()
    if not pids then return nil, err end
    for _, pid in ipairs(pids) do
        local _, send_err = process.send(pid, name, true)
        if send_err and not errors.is(send_err, errors.NOT_FOUND) then err = err or send_err end
    end
    if err then return nil, err end
    return true, nil
end

function M.wait_for_release(board_id: string, gate: string): (boolean?, error?)
    local name = "work.fixture.operation." .. gate .. "." .. board_id
    local scope, open_err = pg.open(SCOPE)
    if not scope then return nil, open_err end
    local released, listen_err = process.listen(name)
    if not released then scope:release(); return nil, listen_err end
    local _, join_err = scope:join(name)
    if join_err then
        process.unlisten(released)
        scope:release()
        return nil, join_err
    end
    local deadline = time.after("60s")
    local ready = false
    local err
    repeat
        local db, db_err = sql.get("app:db")
        if not db then err = db_err; break end
        local rows, read_err = db:query("SELECT released FROM " .. gate .. " WHERE board_id = $1", { board_id })
        local _, release_err = db:release()
        err = read_err or release_err
        if err then break end
        ready = tonumber(rows[1].released) == 1
        if ready then break end
        local selected = channel.select({ released:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
    until ready
    local _, leave_err = scope:leave(name)
    scope:release()
    local _, unlisten_err = process.unlisten(released)
    err = err or leave_err or unlisten_err
    if err then return nil, err end
    return ready, nil
end

function M.before_progress(board_id: string, event: domain.Event): error?
    if (event.body.processed or 0) == 0 then return nil end
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("UPDATE work_bulk_progress_gate SET arrived = 1 WHERE board_id = $1 AND arrived = 0 RETURNING board_id", { board_id }))
    db:release()
    if rows[1] then
        M.arrived()
        local released, err = M.wait_for_release(board_id, "work_bulk_progress_gate")
        if err then return err end
        if not released then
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
    if mode ~= 1 then
        local released, err = M.wait_for_release(board_id, "work_bulk_page_gate")
        if err then return err end
        if not released then
            return interrupted("bulk page waits for its test release", "bulk_page_gate_timeout")
        end
    end
    if mode ~= 0 then
        return interrupted("bulk page is interrupted after its accepted chunk", "bulk_page_interrupted")
    end
    return nil
end

return M
