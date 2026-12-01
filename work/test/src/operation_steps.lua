-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local test = require("test")
local gates = require("gates")
type Map = steps.Map
type Status = Map & { status: string, bulk_id: string?, move_id: string?, job_id: string }
local call = steps.call
local function grant(source: fixture.Handle, target: fixture.Handle)
    assert(target.call("grant", { subject_id = source.actor:id(), mask = 15 }))
end
local function gate(h: fixture.Handle, release: boolean?, principal_id: string?, mode: string?)
    local db = assert(sql.get("app:db"))
    assert(db:execute([[INSERT INTO work_deferred_gate (board_id,principal_id,released,arrived,mode) VALUES ($1,$2,$3,0,$5)
        ON CONFLICT (board_id) DO UPDATE SET released = excluded.released,
        principal_id = CASE WHEN $4 = 1 THEN excluded.principal_id ELSE work_deferred_gate.principal_id END,
        stop_after = CASE WHEN excluded.released = 1 THEN 0 ELSE work_deferred_gate.stop_after END]],
        { h.id, principal_id or h.actor:id(), release and 1 or 0, principal_id and 1 or 0, mode or "execution" }))
    db:release()
    if release then gates.released(h.id, "work_deferred_gate") end
end
local function finished(h: fixture.Handle, id: unknown): Status
    local request = { bulk_id = id }
    local current = call(h, "bulk_status", request) :: Status
    if current.status == "done" or current.status == "failed" or current.status == "cancelled" then return current end
    steps.wait_for_slot(current.job_id)
    return call(h, "bulk_status", request) :: Status
end
local function bulk(h: fixture.Handle, key: string): Status
    return call(h, "bulk", { key = key, query = { where = { field = "estimate", op = "eq", value = 1 } },
        ops_template = { { op = "set", values = { estimate = 2 } } } }) :: Status
end
local function moved(h: fixture.Handle, request: Map): Status
    local started = call(h, "move", request) :: Status
    steps.wait_for_slot(started.job_id)
    local result = call(h, "move_status", { board_id = request.board_id, move_id = started.move_id }) :: Status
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
        local deletion = steps.call(h, "delete", {})
        steps.deleted(h.id, nil, deletion.job_id :: string)
    end
    owned = {}
end

-- A board whose private level is held by an owner principal field.
local function visibility_declaration()
    return { key_prefix = fixture.fresh_prefix(), fields = {
        { code = "title", form = "text", track = true },
        { code = "level", form = "text", index = "key" },
        { code = "owner", type = "principal", index = "key" },
    }, item_types = { { id = "task", process = "flow", fields = { "title", "level", "owner" }, parent_types = { false, "task" } } },
        processes = { { id = "flow", initial = "open", states = { { id = "open", category = "started" } } } },
        visibility = { field = "level", bypass = "admin", levels = {
            { id = "private", holders = { { field = "owner" } } },
        } } }
end

return { board = board, cleanup = cleanup, page_gate = page_gate, release = release, call = call, grant = grant, gate = gate, finished = finished, bulk = bulk, moved = moved, move_request = move_request, visibility_declaration = visibility_declaration }
