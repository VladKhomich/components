-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local storage_types = require("storage_types")
local sql = require("sql")
local job_repo = require("job_repo")
local consts = require("consts")
local rank = require("rank")
local codec = require("codec")
local types = require("types")
local fold_batch = require("fold_batch")
local json = require("json")
local M = {}

-- Rank folds update order independently of item subject versions.

function M.ending(tx: sql.Transaction, board_id: string, batch: storage_types.FoldBatch, exclude: string?): (string?, error?)
    local last, err = item_repo.last_rank(tx, board_id, exclude)
    if err then return nil, err end
    for id, item in pairs(batch.cache) do
        if id ~= exclude and item.rank and (not last or item.rank > last) then last = item.rank end
    end
    return rank.ending(last), nil
end

function M.demand(tx: sql.Transaction, dialect: string, board_id: string, result: storage_types.FoldResult, trace_context: types.TraceContext?): error?
    if result.rebalance_job then return nil end
    local err: error?
    result.rebalance_job, err = job_repo.demand(tx, dialect, board_id, "rebalance", consts.REBALANCE_JOB, board_id, trace_context)
    return err
end

local function neighbor(tx: sql.Transaction, board_id: string, batch: storage_types.FoldBatch, id: string?): (string?, error?)
    if not id then return nil, nil end
    local item, err = item_repo.load(tx, board_id, batch.cache, id)
    if err then return nil, err end
    if not item or item.life ~= "live" then return nil, nil end
    return item.rank, nil
end

-- beside returns the key next to anchor on one side, the batch's unflushed moves included.
local function beside(tx: sql.Transaction, board_id: string, batch: storage_types.FoldBatch, anchor: string, above: boolean, exclude: string): (string?, error?)
    local key, err = item_repo.adjacent_rank(tx, board_id, anchor, above, exclude)
    if err then return nil, err end
    for id, cached in pairs(batch.cache) do
        local r = cached.rank
        if id ~= exclude and r then
            if above and r > anchor and (not key or r < key) then key = r end
            if not above and r < anchor and (not key or r > key) then key = r end
        end
    end
    return key, nil
end

function M.apply_ranked(tx: sql.Transaction, board: types.Board, event: storage_types.FoldEvent, batch: storage_types.FoldBatch, result: storage_types.FoldResult, dialect: string): error?
    local item, err = fold_batch.load(tx, board.board_id, batch, event.body.item)
    if err or not item then return err end
    local after, aerr = neighbor(tx, board.board_id, batch, event.body.after)
    local before, berr = neighbor(tx, board.board_id, batch, event.body.before)
    if aerr or berr then return aerr or berr end
    if after and before and after >= before then before = nil end
    local key: string?
    if not after and not before then
        key, err = M.ending(tx, board.board_id, batch, item.item_id)
    else
        if after and not before then before, err = beside(tx, board.board_id, batch, after, true, item.item_id)
        elseif before and not after then after, err = beside(tx, board.board_id, batch, before, false, item.item_id) end
        if err then return err end
        key = rank.midpoint(after, before)
    end
    if err or not key then return err end
    local previous = item.rank
    item.rank, item.updated_seq, item.updated_at = key, event.seq, event.body.at or item.updated_at
    local _
    if batch.dirty[item.item_id] then
        _, err = item_repo.upsert_many(tx, { item }, 1)
        batch.dirty[item.item_id] = nil
    else
        _, err = item_repo.set_rank(tx, board.board_id, item.item_id, key, event.seq, event.body.at or "")
    end
    if err then return err end
    batch.rank_end = nil
    fold_batch.record(batch, board.board_id, event, "i:" .. item.item_id, "rank", nil, previous, key)
    batch.rows = batch.rows + 1
    if #key > consts.LIMITS.rank_length then return M.demand(tx, dialect, board.board_id, result, batch.trace_context) end
    return nil
end

-- Directional passes keep each batch in board order as it converges on evenly spaced keys.
function M.apply_rebalanced(tx: sql.Transaction, board: types.Board, event: storage_types.FoldEvent, batch: storage_types.FoldBatch): error?
    local range, count = event.body.range, event.body.count
    if not range or not count or count < 1 or count > consts.MAX_REBALANCE_BATCH or range.offset < 0 or range.total < 1
        or (range.direction ~= "left" and range.direction ~= "right") then return codec.corrupt("rank.rebalanced range is malformed") end
    local err = fold_batch.flush(tx, batch)
    if err then return err end
    local total, cerr = item_repo.count(tx, board.board_id)
    if cerr then return cerr end
    if total ~= range.total then
        local _, key_err = job_repo.set_key(tx, board.board_id, "rebalance", board.board_id)
        return key_err
    end
    local rows, qerr = item_repo.rank_page(tx, board.board_id, count, range.offset)
    if qerr or not rows then return qerr end
    for n = 1, #rows do
        local i = range.direction == "left" and n or (#rows - n + 1)
        local row = rows[i]
        local old, rank_err = codec.need(row, "rank")
        if rank_err or not old then return rank_err end
        local key = rank.spaced(range.offset + i, range.total)
        if (range.direction == "left" and key < old) or (range.direction == "right" and key > old) then
            local id, id_err = codec.need(row, "item_id")
            if id_err or not id then return id_err end
            local _, write_err = item_repo.set_rank(tx, board.board_id, id, key, event.seq, event.body.at or "")
            if write_err then return write_err end
        end
    end
    batch.rows = batch.rows + #rows
    batch.rank_end = nil
    local next_state: storage_types.RebalanceState = { direction = range.direction, offset = range.offset, total = range.total }
    if range.direction == "left" then
        next_state.offset = range.offset + count
        if next_state.offset >= range.total then next_state.direction, next_state.offset = "right", range.total end
    else
        next_state.offset = range.offset
    end
    local _, key_err = job_repo.set_key(tx, board.board_id, "rebalance", json.encode(next_state))
    return key_err
end

return M
