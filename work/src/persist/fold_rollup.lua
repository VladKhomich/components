-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local link_repo = require("link_repo")
local item_repo = require("item_repo")
local schema_repo = require("schema_repo")
local storage_types = require("storage_types")
local values = require("values")
local seams = require("seams")
local process = require("process")
local formula = require("formula")
local sql = require("sql")
local types = require("types")
local consts = require("consts")
local codec = require("codec")
local fold_batch = require("fold_batch")
local rollup = require("rollup")
local document = require("document")
local conditions = require("conditions")
local graph_repo = require("graph_repo")
local json = require("json")
local job_repo = require("job_repo")
local fold_process = require("fold_process")

local M = {}

-- Rollup dependencies accumulate through the batch and recompute in item id order.

local function carries(board: types.Board, type_id: string): boolean
    local t = board.model.item_types[type_id]
    for _, key in ipairs(t and t.fields or {}) do if board.model.fields[key].rollup or board.model.fields[key].formula then return true end end
    return false
end

function M.filtered(board: types.Board): boolean
    for _, f in ipairs(board.compiled.fields) do if f.rollup and f.rollup.where ~= nil then return true end end
    return false
end

local function checks(tx: sql.DB | sql.Transaction, board: types.Board, item: types.Item): ({ string }?, error?)
    if item.life == "purged" then return {}, nil end
    local definition, err = schema_repo.process(tx, board, item)
    if err or not definition then return nil, err end
    local state = process.state_of(definition, item.state)
    local ids: { string } = {}
    local function collect(active: types.State?)
        for _, id in ipairs(active and active.invariants or {}) do ids[#ids + 1] = id end
    end
    collect(state)
    for _, region in ipairs(state and state.regions or {}) do
        local active = process.region(item, region.id, definition)
        collect(process.state_of(definition, active.state))
    end
    return ids, nil
end

function M.active(board: types.Board): boolean
    for _, definition in ipairs(board.compiled.processes) do
        for _, state in ipairs(definition.states) do if #(state.invariants or {}) > 0 then return true end end
    end
    for _, f in ipairs(board.compiled.fields) do if f.rollup or f.formula then return true end end
    return false
end

function M.mark(tx: sql.DB | sql.Transaction, board: types.Board, batch: storage_types.FoldBatch, id: string?, seq: integer): error?
    if not id then return nil end
    local item, err = item_repo.load(tx, board.board_id, batch.cache, id)
    if err then return err end
    local invariants: { string } = {}
    if item and item.life ~= "purged" then
        local ids, err = checks(tx, board, item)
        if err or not ids then return err end
        invariants = ids
    end
    if item and item.life ~= "purged" and (carries(board, item.type) or #invariants > 0) then
        batch.affected = batch.affected or {}
        batch.affected[id] = math.max(batch.affected[id] or 0, seq)
    end
    return nil
end

-- observe follows local incoming links and symmetric outgoing links to their holders.
function M.observe(tx: sql.Transaction, board: types.Board, batch: storage_types.FoldBatch, event: storage_types.FoldEvent): error?
    local id = event.body.item
    if not id then return nil end
    local item, err = item_repo.load(tx, board.board_id, batch.cache, id)
    if err or not item then return err end
    if not M.active(board) then
        local ids, ierr = checks(tx, board, item)
        if ierr or not ids then return ierr end
        if #ids == 0 then return nil end
    end
    batch.observed = batch.observed or {}
    batch.observed[id] = event.seq
    local target = event.body.target
    if target and target.board == board.board_id then batch.observed[target.item] = event.seq end
    err = M.mark(tx, board, batch, id, event.seq)
    if not err then err = M.mark(tx, board, batch, item.parent_id, event.seq) end
    if err then return err end
    if event.type == consts.EVENTS.ITEM_PARENTED then
        err = M.mark(tx, board, batch, event.body.previous, event.seq)
    end
    local target = event.body.target
    if not err and target and target.board == board.board_id then
        local relation = event.body.type and board.model.relations[event.body.type]
        if relation and relation.symmetric then err = M.mark(tx, board, batch, target.item, event.seq) end
    end
    return err
end

function M.pending(batch: storage_types.FoldBatch): integer
    local n = 0
    for _ in pairs(batch.affected or {}) do n = n + 1 end
    return n
end

local function sources(tx: sql.Transaction, board: types.Board, item: types.Item, r: types.Rollup, per: integer): ({ types.Item }?, error?)
    local rows: { types.Row }?, err: error?
    if r.of == "children" then
        rows, err = item_repo.children_live(tx, board.board_id, item.item_id, consts.LIMITS.rollup_children)
    else
        local relation = board.model.relations[r.of]
        rows, err = link_repo.relation_sources(tx, board.board_id, item.item_id, r.of, relation and relation.symmetric, consts.LIMITS.rollup_links)
    end
    if err then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, id_err = codec.need(row, "item_id")
        if id_err or not id then return nil, id_err end
        ids[#ids + 1] = id
    end
    return item_repo.many(tx, board.board_id, ids, per)
end

function M.finish(tx: sql.Transaction, board: types.Board, batch: storage_types.FoldBatch, dialect: string): error?
    local err = fold_batch.flush(tx, batch)
    if err then return err end
    if batch.observed and next(batch.observed) then
        local expanded, eerr = graph_repo.expand(tx, dialect, board, batch.observed, batch.per)
        if eerr or not expanded then return eerr end
        local ids: { string } = {}
        for id in pairs(expanded) do ids[#ids + 1] = id end
        local items, ierr = item_repo.many(tx, board.board_id, ids, batch.per)
        if ierr then return ierr end
        for _, item in ipairs(items or {}) do
            batch.cache[item.item_id] = item
            err = M.mark(tx, board, batch, item.item_id, expanded[item.item_id] :: integer)
            if err then return err end
        end
        batch.observed = {}
    end
    if not batch.affected or next(batch.affected) == nil then return nil end
    local ids: { string } = {}
    for id in pairs(batch.affected) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local item, ierr = fold_batch.load(tx, board.board_id, batch, id)
        if ierr or not item then return ierr end
        local rows_by: { [string]: { types.Item } } = {}
        local changed = false
        local t = board.model.item_types[item.type]
        for _, key in ipairs(t and t.fields or {}) do
            local f = board.model.fields[key]
            local r = f.rollup
            if r then
                local rows = rows_by[r.of]
                if not rows then
                    rows, err = sources(tx, board, item, r, batch.per)
                    if err or not rows then return err end
                    rows_by[r.of] = rows
                end
                local selected = rows
                if r.where ~= nil then
                    local filtered, ferr = conditions.filter(tx, board, rows, r.where, dialect, batch.per)
                    if ferr or not filtered then return ferr end
                    selected = filtered
                end
                local value: types.Value?
                if r.fn == "any" then value = #selected > 0
                elseif r.fn == "all" then value = #selected == #rows
                else value = rollup.evaluate(f, board.model, selected) end
                local step: types.PatchStep?
                if value ~= nil then step = document.set_step(item.document, f.id, value)
                else step = document.remove_step(item.document, f.id, "unset") end
                if step then fold_batch.patch(batch, item.document, { step }); changed = true end
            end
        end
        local patches, findings = formula.evaluate(board, item)
        local ids, ierr = checks(tx, board, item)
        if ierr or not ids then return ierr end
        if #ids > 0 then
            local allowed, declared, err = seams.guard(board, item, nil, ids)
            if err then findings[#findings + 1] = { code = "guard_unavailable", message = err:message() }
            elseif not allowed then
                for _, finding in ipairs(declared or {}) do findings[#findings + 1] = finding end
            end
        end
        if #patches > 0 then fold_batch.patch(batch, item.document, patches); changed = true end
        if not values.equal(item.findings or {}, findings) then item.findings = findings; changed = true end
        if changed then
            local seq = batch.affected[id] :: integer
            if seq >= item.updated_seq then
                item.updated_at = (batch.times and batch.times[seq]) or item.updated_at
            end
            item.updated_seq = math.max(item.updated_seq, seq)
            batch.dirty[id] = true
            local aerr = fold_process.advance(tx, dialect, board.board_id, id, batch.trace_context)
            if aerr then return aerr end
        end
        batch.rows = batch.rows + 1
    end
    batch.affected = {}
    return nil
end

-- Schema backfill demands a board slot; range events advance its generation cursor.

function M.demand(tx: sql.Transaction, dialect: string, board: types.Board, result: storage_types.FoldResult, trace_context: types.TraceContext?): error?
    local err: error?
    result.recompute_job, err = job_repo.demand(tx, dialect, board.board_id, "recompute", consts.RECOMPUTE_JOB,
        json.encode({ generation = board.generation, after = "" }), trace_context)
    return err
end

function M.apply_recomputed(tx: sql.Transaction, board: types.Board, event: storage_types.FoldEvent, batch: storage_types.FoldBatch): error?
    local range = event.body.recompute
    if not range then return codec.corrupt("recompute event lacks range") end
    if range.generation ~= board.generation then return nil end
    local jobs_rows, jerr = job_repo.state(tx, board.board_id, "recompute")
    if jerr then return jerr end
    local row = jobs_rows and jobs_rows[1]
    if not row then return nil end
    local state, decode_err = codec.stored(row.key, {} :: types.JsonObject)
    if decode_err or not state then return decode_err end
    if state.after ~= range.after or state.generation ~= range.generation then return nil end
    local err = fold_batch.flush(tx, batch)
    if err then return err end
    local ids, range_err = item_repo.id_range(tx, board.board_id, range.after, range.through, consts.MAX_REBUILD_BATCH)
    if range_err then return range_err end
    for _, id in ipairs(ids or {}) do
        err = M.mark(tx, board, batch, id, event.seq)
        if err then return err end
    end
    local _, key_err = job_repo.set_key(tx, board.board_id, "recompute", json.encode({ generation = range.generation, after = range.through }))
    return key_err
end

return M
