-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local test = require("test")
local gates = require("gates")
type Map = steps.Map
type Status = Map & { status: string, bulk_id: string?, move_id: string? }
local call = steps.call
local function grant(source: fixture.Handle, target: fixture.Handle)
    assert(target.call("grant", { subject_id = source.actor:id(), mask = 15 }))
end
local function gate(h: fixture.Handle, release: boolean?, principal_id: string?)
    local db = assert(sql.get("app:db"))
    assert(db:execute([[INSERT INTO work_deferred_gate (board_id,principal_id,released,arrived) VALUES ($1,$2,$3,0)
        ON CONFLICT (board_id) DO UPDATE SET released = excluded.released,
        principal_id = CASE WHEN $4 = 1 THEN excluded.principal_id ELSE work_deferred_gate.principal_id END,
        stop_after = CASE WHEN excluded.released = 1 THEN 0 ELSE work_deferred_gate.stop_after END]],
        { h.id, principal_id or h.actor:id(), release and 1 or 0, principal_id and 1 or 0 }))
    db:release()
    if release then gates.released(h.id, "work_deferred_gate") end
end
local function finished(h: fixture.Handle, id: unknown): Status
    local status: Status?
    steps.wait_for("bulk completion", function(): boolean
        local current = call(h, "bulk_status", { bulk_id = id }) :: Status
        status = current
        return current.status == "done" or current.status == "failed" or current.status == "cancelled"
    end)
    return assert(status)
end
local function bulk(h: fixture.Handle, key: string): Status
    return call(h, "bulk", { key = key, query = { where = { field = "estimate", op = "eq", value = 1 } },
        ops_template = { { op = "set", values = { estimate = 2 } } } }) :: Status
end
local function moved(h: fixture.Handle, request: Map): Status
    local started = call(h, "move", request) :: Status
    local status: Status?
    steps.wait_for("move completion", function(): boolean
        local current = call(h, "move_status", { board_id = request.board_id, move_id = started.move_id }) :: Status
        status = current
        return current.status == "done" or current.status == "failed"
    end)
    local result = assert(status)
    test.eq(result.status, "done")
    return result
end
local function move_request(target: fixture.Handle, id: string, key: string): Map
    return { item = id, to_board = target.id, key = key, map = { type = {}, state = {}, fields = {}, relations = {} } }
end
local function page_gate(h: fixture.Handle, interrupt: boolean)
    local db = assert(sql.get("app:db"))
    assert(db:execute("INSERT INTO work_bulk_page_gate (board_id, arrived, released, interrupt) VALUES ($1,0,$2,$3)",
        { h.id, interrupt and 1 or 0, interrupt and 1 or 0 }))
    db:release()
end
local function release(h: fixture.Handle, gate_name: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("UPDATE " .. gate_name .. " SET released = 1 WHERE board_id = $1", { h.id }))
    db:release()
    gates.released(h.id, gate_name)
end
local owned: { fixture.Handle } = {}
local function board(options: { bare: boolean?, declaration: unknown?, member_only: boolean? }?): fixture.Handle
    local h = fixture.board(options)
    owned[#owned + 1] = h
    return h
end
local function cleanup()
    for _, h in ipairs(owned) do
        assert(h.call("delete", {}))
        steps.deleted(h.id)
    end
    if #owned > 0 then
        steps.retention_sweep(function(): boolean
            local db = assert(sql.get("app:db"))
            local remaining = 0
            for _, h in ipairs(owned) do
                local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_work_prefix WHERE board_id = $1", { h.id }))
                remaining = remaining + (tonumber(rows[1].n) :: integer)
            end
            db:release()
            return remaining == 0
        end)
    end
    owned = {}
end
return { board = board, cleanup = cleanup, page_gate = page_gate, release = release, call = call, grant = grant, gate = gate, finished = finished, bulk = bulk, moved = moved, move_request = move_request }
