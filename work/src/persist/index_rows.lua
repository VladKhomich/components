-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local sql = require("sql")
local generated = require("generated")
local bulk = require("bulk")
local tables = require("tables")
local codec = require("codec")
local types = require("types")
local json = require("json")
local jobs = require("jobs")
local job_rows = require("job_rows")
local storage = require("storage")
local consts = require("consts")
local fold_batch = require("fold_batch")

local access_rows = require("access_rows")
local M = {}

-- Generated rows follow every item row changed by a fold, including subtree writes.

local function write_batch(tx: sql.Transaction, board: types.Board, ids: { string }, per: integer): error?
    local items, err = item_repo.many(tx, board.board_id, ids, per)
    if err or not items then return err end
    local l = tables.layout(board.compiled)
    local rows: { types.IndexRow } = {}
    local gone: { string } = {}
    for _, item in ipairs(items) do
        if item.life == "purged" then gone[#gone + 1] = item.item_id
        else
            local aerr = access_rows.record(tx, board, item)
            if aerr then return aerr end
            local row, rerr = tables.row(board, item, l)
            if rerr or not row then return rerr end
            rows[#rows + 1] = row
        end
    end
    local t = tables.of(board.board_id, l)
    _, err = bulk.delete_in(tx, t.names.item, nil, {}, "item_id", gone, per)
    if not err then
        -- Retire usage immediately. Other set values remain on the retention path.
        _, err = bulk.delete_in(tx, t.names.set, "col LIKE 'region!_%' ESCAPE '!'", {}, "item_id", gone, per)
    end
    if not err then err = generated.write_rows(tx, t, rows, per) end
    return err
end

local function write(tx: sql.Transaction, board: types.Board, ids: { string }, per: integer): error?
    for first = 1, #ids, per do
        local chunk: { string } = {}
        for i = first, math.min(first + per - 1, #ids) do chunk[#chunk + 1] = ids[i] end
        local err = write_batch(tx, board, chunk, per)
        if err then return err end
    end
    return nil
end

function M.changed(tx: sql.Transaction, board: types.Board, applied: integer, through: integer, per: integer): error?
    local rows, err = tx:query("SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND updated_seq > $2 AND updated_seq <= $3 ORDER BY item_id",
        { board.board_id, applied, through })
    if err then return err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local decoded_3, decode_err = codec.need(row, "item_id")
        if decode_err then return decode_err end
        local decoded_3 = decoded_3 :: string
        ids[#ids + 1] = decoded_3
    end
    if #ids == 0 then return nil end
    return write(tx, board, ids, per)
end

function M.demand(tx: sql.Transaction, dialect: string, board: types.Board, result: storage.FoldResult, fields: { string }, trace_context: types.TraceContext?): error?
    local job, err = jobs.enqueue_tx(tx, dialect, { namespace = "kickside.work", scope = "reindex", key = board.board_id,
        owner_locator = { kind = "component", id = board.board_id }, slot = true, demand = true, job_type = consts.REINDEX_JOB,
        trace_context = trace_context, immutable_payload = { board_id = board.board_id } })
    if err then return err end
    local id = job and codec.text(job.id)
    if not id then return codec.corrupt("reindex enqueue returned no job id") end
    err = fold_batch.exec(tx, [[INSERT INTO kickside_work_job (board_id, job_id, job_type, key, status, error)
        VALUES ($1, $2, 'reindex', $3, 'pending', NULL) ON CONFLICT (board_id, job_id) DO UPDATE SET
        key = excluded.key, status = 'pending', error = NULL]],
        { board.board_id, id, json.encode({ generation = board.generation, after = "", fields = fields }) })
    result.reindex_job = id
    return err
end

function M.backfill(tx: sql.Transaction, dialect: string, board_id: string, limit: integer, per: integer): (storage.ReindexBatch?, error?)
    -- The fold takes the same write lock. Both paths read current items and
    -- upsert the same derived rows, so a range never overwrites a newer edit.
    local board, board_err = board_repo.get(tx, board_id, dialect)
    if board_err then return nil, board_err end
    local demand, demand_err = job_rows.demand(tx, board_id, "reindex")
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
    local rows, range_err = item_repo.page_ids(tx, board_id, state.after :: string, limit)
    if range_err then return nil, range_err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, item_err = codec.need(row, "item_id")
        if item_err or not id then return nil, item_err end
        ids[#ids + 1] = id
    end
    if #ids == 0 then
        local done, finish_err = job_rows.finish_rebuild(tx, board_id, job_id, "reindex", job.key)
        if finish_err then return nil, finish_err end
        return { done = done, completed = done }, nil
    end
    local err = write(tx, board, ids, per)
    if err then return nil, err end
    state.after = ids[#ids]
    err = fold_batch.exec(tx, "UPDATE kickside_work_job SET key = $1 WHERE board_id = $2 AND job_id = $3",
        { json.encode(state), board_id, job_id })
    if err then return nil, err end
    return { done = false }, nil
end

return M
