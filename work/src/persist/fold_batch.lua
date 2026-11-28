-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local storage = require("storage")
-- Shared state and row helpers of the fold: the batch a fold accumulates, change rows, item writes and tracked
-- field values. Every event family folds through them.
local json = require("json")
local sql = require("sql")
local schema_repo = require("schema_repo")
local document = require("document")
local intervals = require("intervals")
local codec = require("codec")
local types = require("types")

local M = {}

-- record appends one change row for the event being folded.
function M.record(batch: storage.FoldBatch, board_id: string, event: storage.FoldEvent, subject: string, kind: string, field_id: integer?, before: unknown, after: unknown)
    local n = (batch.written[event.seq] or 0) + 1
    batch.written[event.seq] = n
    local body = event.body
    batch.history[#batch.history + 1] = { board_id, event.seq, n, subject, kind, field_id or sql.NULL, codec.encode(before), codec.encode(after),
        body.actor or "", body.source or sql.NULL, body.origin and json.encode(body.origin) or sql.NULL, body.at or "" }
end

-- patch counts changes in held fields across one document patch.
function M.patch(batch: storage.FoldBatch, doc: types.Document, patch: { types.PatchStep })
    for _, step in ipairs(patch) do
        local before = document.value(doc, step.f) ~= nil
        document.apply_patch(doc, { step })
        local after = document.value(doc, step.f) ~= nil
        if before ~= after then batch.usage[step.f] = (batch.usage[step.f] or 0) + (after and 1 or -1) end
    end
end

-- held adds all held field ids, including retired fields, to the usage deltas.
function M.held(batch: storage.FoldBatch, doc: types.Document, sign: integer)
    for key, cell in pairs(doc) do
        local id = math.tointeger(tonumber(key))
        if id and cell.p ~= nil then batch.usage[id] = (batch.usage[id] or 0) + sign end
    end
end

-- flush writes the changed items and drops the cache, so set-based statements see and leave consistent rows.
function M.flush(tx: storage.Executor, batch: storage.FoldBatch): error?
    local interval_err = intervals.flush(tx, batch)
    if interval_err then return interval_err end
    local ids: { string } = {}
    for id in pairs(batch.dirty) do ids[#ids + 1] = id end
    table.sort(ids)
    local items: { types.Item } = {}
    for _, id in ipairs(ids) do
        local item = batch.cache[id]
        if item then items[#items + 1] = item end
    end
    local _, write_err = item_repo.upsert_many(tx, items, batch.per)
    if write_err then return errors.wrap(write_err, "item write failed") end
    local _, err = schema_repo.add_usage(tx, batch.board_id, batch.usage, batch.per)
    if err then return err end
    batch.usage = {}
    batch.dirty = {}
    batch.cache = {}
    return nil
end

function M.load(tx: storage.Executor, board_id: string, batch: storage.FoldBatch, item_id: string?): (types.Item?, error?)
    if not item_id then return nil, codec.corrupt("event names no item") end
    local item, err = item_repo.load(tx, board_id, batch.cache, item_id)
    if err then return nil, err end
    if not item then return nil, codec.corrupt("event names unknown item " .. item_id) end
    return item, nil
end

function M.touch(batch: storage.FoldBatch, item: types.Item, seq: integer)
    item.version = item.version + 1
    item.updated_seq = seq
    item.updated_at = batch.at or item.updated_at
    batch.dirty[item.item_id] = true
end

-- track writes value rows for the patch steps of fields declared track.
function M.track(batch: storage.FoldBatch, board: types.Board, event: storage.FoldEvent, item: types.Item, patch: { types.PatchStep })
    if (event.body.audit or board.compiled.policy.audit) ~= "fields" then return end
    for _, step in ipairs(patch) do
        local field = board.model.by_id[step.f]
        if field and field.track then
            local kind = step.unset and "unset" or step.clear and "clear" or "set"
            M.record(batch, board.board_id, event, "i:" .. item.item_id, kind, step.f, step.before, step.v)
        end
    end
end

-- track_intervals shifts the interval of each patched field declared intervals.
function M.track_intervals(tx: storage.Executor, batch: storage.FoldBatch, board: types.Board, event: storage.FoldEvent, item: types.Item, patch: { types.PatchStep }): error?
    for _, step in ipairs(patch) do
        local field = board.model.by_id[step.f]
        if field and field.intervals then
            local key = intervals.field_key(step.f)
            local err: error?
            if step.v ~= nil then
                err = intervals.shift(tx, batch, board.board_id, item.item_id, key, event.seq, intervals.value_key(step.v), event.body.at or "", event.body.actor :: string, step.before ~= nil and intervals.value_key(step.before) or "null")
            else
                err = intervals.close(tx, batch, board.board_id, item.item_id, key, event.body.at or "", { seq = event.seq, actor = event.body.actor :: string })
            end
            if err then return err end
        end
    end
    return nil
end

return M
