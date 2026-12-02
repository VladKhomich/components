-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
-- Folds board events into the work tables. Runs inside the projection
-- transaction; board.applied_seq covers every event at or below it.
local json = require("json")
local time = require("time")
local sql = require("sql")
local consts = require("consts")
local history_repo = require("history_repo")
local storage = require("storage")
local codec = require("codec")
local receipt_repo = require("receipt_repo")
local types = require("types")
local fold_batch = require("fold_batch")
local fold_schema = require("fold_schema")
local fold_items = require("fold_items")
local fold_rank = require("fold_rank")
local fold_rollup = require("fold_rollup")
local fold_process = require("fold_process")
local fold_moves = require("fold_moves")

local index_rows = require("index_rows")

local plugin_rows = require("plugin_rows")
local M = {}

local EV = consts.EVENTS
local ITEM_EVENTS: { [string]: boolean } = {
    [EV.STAGE_ENTERED] = true, [EV.STAGE_PROGRESSED] = true, [EV.STAGE_REPORTED] = true, [EV.APPROVAL_RECORDED] = true, [EV.TIMER_FIRED] = true,
    [EV.ITEM_CREATED] = true, [EV.ITEM_CHANGED] = true, [EV.ITEM_TRANSITIONED] = true, [EV.ITEM_MIGRATED] = true, [EV.ITEM_PARENTED] = true,
    [EV.ITEM_LINKED] = true,
    [EV.ITEM_UNLINKED] = true, [EV.ITEM_PURGED] = true, [EV.ITEM_DELETED] = true, [EV.ITEM_RESTORED] = true,
    [EV.ITEM_CHECKED] = true,
}
local MOVE_EVENTS: { [string]: boolean } = { [consts.EVENTS.MOVE_PREPARED] = true,
    [consts.EVENTS.ITEM_MOVED_IN] = true, [consts.EVENTS.ITEM_MOVED_OUT] = true }
local COMMENT_EVENTS: { [string]: boolean } = { [EV.COMMENT_ADDED] = true, [EV.COMMENT_EDITED] = true, [EV.COMMENT_DELETED] = true }

function M.decode(raw: storage.RawEvent): (storage.FoldEvent?, error?)
    local seq = math.tointeger(tonumber(raw.seq))
    if not seq then return nil, codec.corrupt("event without a seq") end
    local body: unknown = raw.body
    if type(body) == "string" then body = json.decode(body) end
    local t = raw.type
    if t ~= EV.PLUGIN_REBUILD and t ~= EV.BOARD_UPDATED and t ~= EV.COMMAND_RECORDED and t ~= EV.PLUGIN_CONFIGURED and t ~= EV.SCHEMA_APPLIED and t ~= EV.ITEM_RANKED and t ~= EV.RANK_REBALANCED and t ~= EV.ROLLUPS_RECOMPUTED and t ~= consts.EVENTS.BULK_PROGRESS and not MOVE_EVENTS[t] and not ITEM_EVENTS[t] and not COMMENT_EVENTS[t] then return nil, nil end
    if type(body) ~= "table" then return nil, codec.corrupt("event " .. seq .. " (" .. t .. ") has a malformed body") end
    -- Work is the only writer of these event types (declared outputs of its
    -- binding); each body has the shape its planner built.
    return { id = raw.id, trace_context = raw.trace_context, seq = seq, type = t, body = body :: types.EventBody }, nil
end

-- fold(tx, dialect, board_id, events, to_seq, row_budget) folds one prefetched
-- batch. It stops after the event that brings the batch to row_budget rows and
-- reports that event as last_seq; the rest of the batch is delivered again.
function M.fold(tx: sql.Transaction, dialect: string, per: integer, board_id: string, events: { storage.RawEvent }, to_seq: integer, row_budget: integer): (storage.FoldResult?, error?)
    local loaded, err = board_repo.get(tx, board_id, dialect)
    local board: types.Board? = loaded
    if err then return nil, err end
    local result: storage.FoldResult = { last_seq = to_seq }
    local metadata, meta_err = board_repo.get_meta(tx, board_id)
    if meta_err then return nil, meta_err end
    local applied = math.max(board and board.applied_seq or 0, metadata and metadata.applied_seq or 0)
    local batch: storage.FoldBatch = { per = per, cache = {}, dirty = {}, history = {}, rows = 0, written = {}, board_id = board_id, usage = {} }
    local parsed: { storage.FoldEvent } = {}
    local ids: { string } = {}
    local seen: { [string]: boolean } = {}
    for _, raw in ipairs(events) do
        local event, derr = M.decode(raw)
        if derr then return nil, derr end
        if event and event.seq > applied then
            parsed[#parsed + 1] = event
            local id = event.body.item
            if id and not seen[id] then ids[#ids + 1] = id; seen[id] = true end
        end
    end
    local held, load_err = item_repo.many(tx, board_id, ids, per)
    if load_err then return nil, load_err end
    for _, item in ipairs(held or {}) do batch.cache[item.item_id] = item end
    for _, event in ipairs(parsed) do
        if event and event.seq > applied then
            if event.trace_context or event.id then
                local source = event.trace_context
                batch.trace_context = { trace_id = source and source.trace_id or event.id, run_id = source and source.run_id or event.id,
                    correlation_key = source and source.correlation_key, caused_by_event_id = event.id or (source and source.caused_by_event_id) }
            else batch.trace_context = nil end
            batch.at = event.body.at
            batch.times = batch.times or {}
            if event.body.at then batch.times[event.seq] = event.body.at end
            if event.body.command_key and event.body.receipt then
                local receipt = event.body.receipt
                local _, receipt_err = receipt_repo.record(tx, board_id, event.body.command_key, receipt.request_hash,
                    event.body.actor, event.body.at, receipt.result, event.seq)
                if receipt_err then return nil, receipt_err end
            end
            if event.type == EV.BOARD_UPDATED then
                local _, meta_err = board_repo.fold_meta(tx, board_id, event)
                err = meta_err
                batch.rows = batch.rows + 1
            elseif event.type == EV.COMMAND_RECORDED then
                if not event.body.receipt or not event.body.command_key then return nil, codec.corrupt("command receipt is incomplete") end
            elseif event.type == consts.EVENTS.BULK_PROGRESS then
                batch.rows = batch.rows + 1
            elseif MOVE_EVENTS[event.type] and board then
                err = fold_moves.apply(tx, dialect, board, event, batch, result)
            elseif event.type == EV.SCHEMA_APPLIED then
                board, err = fold_schema.apply_schema(tx, dialect, board, board_id, event, batch, result)
            elseif not board then
                err = codec.corrupt("board event before its schema")
            elseif event.type == EV.PLUGIN_REBUILD then
                local _, plugin_err = plugin_rows.rebuild(tx, board_id, event)
                err = plugin_err
                if not err then result.plugin_job, err = plugin_rows.enroll(tx, dialect, board_id) end
            elseif event.type == EV.PLUGIN_CONFIGURED then
                local _, plugin_err = plugin_rows.configure(tx, board_id, event)
                err = plugin_err
                if not err then result.plugin_job, err = plugin_rows.enroll(tx, dialect, board_id) end
                if not err then
                    fold_batch.record(batch, board_id, event, "plugin:" .. (event.body.plugin or ""), "plugin", nil, nil,
                        { plugin = event.body.plugin, config = event.body.config })
                    batch.rows = batch.rows + 1
                end
            elseif event.type == EV.ROLLUPS_RECOMPUTED then
                err = fold_rollup.apply_recomputed(tx, board, event, batch)
            elseif event.type == EV.STAGE_ENTERED or event.type == EV.STAGE_PROGRESSED or event.type == EV.STAGE_REPORTED
                or event.type == EV.APPROVAL_RECORDED or event.type == EV.TIMER_FIRED then
                err = fold_process.apply(tx, dialect, board, event, batch)
            elseif event.type == EV.ITEM_CREATED then
                err = fold_items.apply_created(tx, board, event, batch, result, dialect)
            elseif event.type == EV.ITEM_RANKED then
                err = fold_rank.apply_ranked(tx, board, event, batch, result, dialect)
            elseif event.type == EV.RANK_REBALANCED then
                err = fold_rank.apply_rebalanced(tx, board, event, batch)
            elseif event.type == EV.ITEM_CHANGED then
                err = fold_items.apply_changed(tx, board, event, batch)
            elseif event.type == EV.ITEM_TRANSITIONED then
                err = fold_items.apply_transitioned(tx, board, event, batch, dialect)
            elseif event.type == EV.ITEM_MIGRATED then
                err = fold_items.apply_migrated(tx, board, event, batch, dialect)
            elseif event.type == EV.ITEM_PARENTED then
                err = fold_items.apply_parented(tx, board, event, batch)
            elseif event.type == EV.ITEM_LINKED then
                err = fold_items.apply_link(tx, board, event, batch, true)
            elseif event.type == EV.ITEM_UNLINKED then
                err = fold_items.apply_link(tx, board, event, batch, false)
            elseif event.type == EV.ITEM_PURGED then
                err = fold_items.apply_purged(tx, board, event, batch)
            elseif event.type == EV.ITEM_DELETED then
                err = fold_items.apply_life(tx, board, event, batch, true, dialect)
            elseif event.type == EV.ITEM_RESTORED then
                err = fold_items.apply_life(tx, board, event, batch, false, dialect)
            elseif event.type ~= EV.ITEM_CHECKED then
                err = fold_items.apply_comment(tx, board, event, batch)
            end
            if err then return nil, errors.wrap(err, "fold of event " .. tostring(event.seq) .. " failed") end
            if event.body.findings then
                local item, read_err = fold_batch.load(tx, board_id, batch, event.body.item)
                if read_err or not item then return nil, read_err end
                item.findings = event.body.findings
                batch.dirty[item.item_id] = true
                batch.stamped = batch.stamped or {}
                batch.stamped[item.item_id] = event.seq
                if event.type == EV.ITEM_CHECKED then
                    item.updated_seq, item.updated_at = event.seq, batch.at
                    batch.rows = batch.rows + 1
                end
            end
            if board and event.type ~= EV.ITEM_CHECKED and event.type ~= EV.BOARD_UPDATED and event.type ~= EV.PLUGIN_CONFIGURED and event.type ~= EV.SCHEMA_APPLIED and event.type ~= EV.ROLLUPS_RECOMPUTED then
                err = fold_rollup.observe(tx, board, batch, event)
                if err then return nil, err end
            end
            if 2 * (batch.rows + fold_rollup.pending(batch)) >= row_budget then
                result.last_seq = event.seq
                break
            end
        end
    end
    if not board then return result, nil end
    err = fold_batch.flush(tx, batch)
    if not err then err = fold_process.flush_checkpoints(tx, batch) end
    if not err and fold_rollup.filtered(board) then err = index_rows.changed(tx, board, applied, result.last_seq, per) end
    if not err then _, err = history_repo.insert(tx, batch.history, per) end
    if not err then err = fold_rollup.finish(tx, board, batch, dialect) end
    if not err then err = fold_batch.flush(tx, batch) end
    if not err then err = index_rows.changed(tx, board, applied, result.last_seq, per) end
    if err then return nil, err end
    if result.last_seq > board.applied_seq then
        local instant, at_err
        if batch.at then instant, at_err = time.parse(time.RFC3339, batch.at) end
        if at_err then return nil, codec.corrupt("board event time is invalid") end
        local due = instant and instant:unix_nano() // 1000000 or 0
        -- This checkpoint commits with the rows that can change eligibility.
        -- A coalesced Core wake can therefore recover their board from storage.
        local _, err = board_repo.checkpoint(tx, board_id, result.last_seq, board.counter, due)
        if err then return nil, err end
    end
    return result, nil
end

return M
