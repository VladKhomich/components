-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local sql = require("sql")
local item_index = require("item_index")
local codec = require("codec")
local types = require("types")
local json = require("json")
local jobs = require("jobs")
local job_repo = require("job_repo")
local storage = require("storage")
local consts = require("consts")
local M = {}

-- Every changed item, including subtree edits, refreshes its derived rows.
function M.changed(tx: storage.Executor, board: types.Board, applied: integer, through: integer, per: integer): error?
    local ids, err = item_repo.changed_ids(tx, board.board_id, applied, through)
    if err or not ids then return err end
    local _, write_err = item_index.write(tx, board, ids, per)
    return write_err
end

function M.demand(tx: sql.Transaction, dialect: string, board: types.Board, result: storage.FoldResult, fields: { string }, trace_context: types.TraceContext?): error?
    local job, err = jobs.enqueue_tx(tx, dialect, { namespace = "kickside.work", scope = "reindex", key = board.board_id,
        owner_locator = { kind = "component", id = board.board_id }, slot = true, demand = true, job_type = consts.REINDEX_JOB,
        trace_context = trace_context, immutable_payload = { board_id = board.board_id } })
    if err then return err end
    local id = job and codec.text(job.id)
    if not id then return codec.corrupt("reindex enqueue returned no job id") end
    local _, write_err = job_repo.demand_reindex(tx, board.board_id, id, json.encode({ generation = board.generation, after = "", fields = fields }))
    result.reindex_job = id
    return write_err
end

function M.backfill(tx: sql.Transaction, dialect: string, board_id: string, limit: integer, per: integer): (storage.ReindexBatch?, error?)
    -- The fold takes the same write lock. Both paths read current items and
    -- upsert the same derived rows, so a range never overwrites a newer edit.
    local board, board_err = board_repo.get(tx, board_id, dialect)
    if board_err then return nil, board_err end
    local demand, demand_err = job_repo.demand(tx, board_id, "reindex")
    if demand_err then return nil, demand_err end
    local job = demand and demand[1]
    if not board or not job then
        return nil, errors.new({ kind = errors.NOT_FOUND, details = { code = "resource_not_found" }, message = "reindex demand is missing" })
    end
    if job.status == "done" then return { done = true }, nil end
    local state, decode_err = codec.stored(job.key, {} :: types.JsonObject)
    if decode_err then return nil, decode_err end
    local state = state :: types.JsonObject
    if type(state.after) ~= "string" or state.generation ~= board.generation then
        return nil, codec.corrupt("reindex demand does not match the current generation")
    end
    local job_id, id_err = codec.need(job, "job_id")
    if id_err or not job_id then return nil, id_err end
    local ids, range_err = item_repo.page_live_ids(tx, board_id, state.after :: string, limit)
    if range_err or not ids then return nil, range_err end
    if #ids == 0 then
        local done, finish_err = job_repo.finish_rebuild(tx, board_id, job_id, "reindex", job.key)
        if finish_err then return nil, finish_err end
        return { done = done, completed = done }, nil
    end
    local _, err = item_index.write(tx, board, ids, per)
    if err then return nil, err end
    state.after = ids[#ids]
    local _, advance_err = job_repo.advance_reindex(tx, board_id, job_id, json.encode(state))
    if advance_err then return nil, advance_err end
    return { done = false }, nil
end

return M
