-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local json = require("json")
local client = require("client")
local index_rows = require("index_rows")
local store = require("store")
local work = require("work")
local M = {}

function M.enqueue(board_id: string, generation: integer)
    local db = assert(store.open())
    assert(db:execute([[INSERT INTO kickside_work_job (board_id, job_id, job_type, key, status)
        VALUES ($1, 'sprint-close-rebuild', 'reindex', $2, 'pending')]],
        { board_id, json.encode({ generation = generation, after = "", fields = { "title" } }) }))
    db:release()
end

local function rebuild(board_id: string, through: string)
    local db = assert(store.open())
    local board = assert(store.board(db, board_id))
    M.enqueue(board_id, board.generation)
    local tx = assert(db:begin())
    assert(index_rows.backfill(tx, db:type(), board_id, 500, 100))
    local job = assert(tx:query("SELECT key FROM kickside_work_job WHERE board_id = $1 AND job_type = 'reindex'", { board_id }))[1]
    assert(json.decode(job.key).after >= through)
    assert(assert(store.board(tx, board_id)).applied_seq == board.applied_seq)
    assert(tx:commit())
    db:release()
end

-- Interleave precisely after Planning reads the schema and before it reads the item.
function M.call(method: string, input: work.Row): (unknown, error?)
    local result, err = client.call(method, input)
    if not result or err then return result, err end
    local board_id = input.board_id :: string
    local through = method == "get_schema" and ctx.get("sprint_reference_rebuild_through")
    if type(through) == "string" then rebuild(board_id, through) end
    local edit_after = ctx.get("planning_edit_after") or "get_schema"
    local sprint = method == edit_after and ctx.get("sprint_reference_edit_sprint")
    if type(sprint) == "string" then
        local written, write_err = client.call("apply", { board_id = board_id, key = "interleaved-date", mode = "atomic",
            ops = { { op = "set", item = sprint, values = { planning_end = "2026-11-05" } } } })
        assert(written, tostring(write_err))
        assert(written.outcomes[1].status == "applied")
    end
    return result, nil
end

return M
