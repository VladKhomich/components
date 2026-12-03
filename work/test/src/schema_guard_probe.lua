-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local json = require("json")
local sql = require("sql")
local domain = require("domain")
local gates = require("gates")
local M = {}

local function open(): sql.DB
    local db = assert(sql.get("app:db"))
    return db
end

function M.arm(board_id: string, action: domain.Row?)
    local db = open()
    assert(db:execute("INSERT INTO work_schema_guard_probe (board_id, action, calls) VALUES ($1,$2,'[]')",
        { board_id, action and assert(json.encode(action)) or "" }))
    db:release()
end

function M.calls(board_id: string): { domain.Row }
    local db = open()
    local rows = assert(db:query("SELECT calls FROM work_schema_guard_probe WHERE board_id=$1", { board_id }))
    db:release()
    return assert(json.decode(rows[1].calls)) :: { domain.Row }
end

-- Run the competing command after Work has released its prepare snapshot and
-- before it takes Core's append lock. Record the actual Core write requests.
function M.interleave(client: domain.ThreadClient, board_id: string, record: boolean?): (domain.ThreadClient?, error?)
    local db = open()
    local rows = assert(db:query("SELECT action FROM work_schema_guard_probe WHERE board_id=$1", { board_id }))
    local row = rows[1]
    local action = row and row.action ~= "" and assert(json.decode(row.action)) :: domain.Row or nil
    if action and action.skip_schema and record == false then
        db:release()
        return client
    end
    if action then
        assert(db:execute("UPDATE work_schema_guard_probe SET action='' WHERE board_id=$1", { board_id }))
    end
    db:release()
    if not row then return client end
    if action then
        if action.wait then
            local db = open()
            assert(db:execute("UPDATE work_schema_guard_probe SET arrived=1 WHERE board_id=$1", { board_id }))
            db:release()
            gates.arrived()
            local released, err = gates.wait_for_release(board_id, "work_schema_guard_probe")
            if err then return nil, err end
            if not released then
                return nil, errors.new({ kind = errors.TIMEOUT, message = "schema guard waits for its test release" })
            end
        else
            local result, err = funcs.call("app:work_call", { board_id = board_id, op = action.method, request = action.request })
            assert(result, tostring(err))
        end
    end
    if record == false then return client end
    return ({
        append_events = function(_self: domain.ThreadClient, request: domain.ThreadRequest): (unknown, error?)
            local calls = M.calls(board_id)
            calls[#calls + 1] = request
            local db = open()
            assert(db:execute("UPDATE work_schema_guard_probe SET calls=$1 WHERE board_id=$2",
                { assert(json.encode(calls)), board_id }))
            db:release()
            return client:append_events(request)
        end,
    } :: unknown) :: domain.ThreadClient
end

return M
