-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
-- Value intervals (spec 6.7): each period an item held a state, a category or the value of a field declared
-- intervals. The fold opens an interval when a value starts and closes it when the value changes, the item
-- is deleted or the event is a restore; ended_at is NULL while a period is open.
local sql = require("sql")
local values = require("values")
local repository = require("repository")
local types = require("types")

local M = {}

M.STATE = "state"
M.CATEGORY = "category"

-- field_key names the interval of a declared field.
function M.field_key(field_id: integer): string
    return tostring(field_id)
end

-- value_key is the text an interval of a field value is filed under.
function M.value_key(value: types.Value): string
    return values.canonical(value)
end

local function flush_opens(tx: storage.Executor, batch: storage.FoldBatch): error?
    local _, err = repository.insert_opens(tx, batch.intervals or {}, batch.per)
    if not err then batch.intervals = {} end
    return err
end

local function flush_ends(tx: storage.Executor, batch: storage.FoldBatch): error?
    local _, err = repository.close_many(tx, batch.board_id, batch.interval_ends or {}, batch.per)
    if not err then batch.interval_ends = {} end
    return err
end

-- flush makes pending intervals visible before a predicate reads them.
function M.flush(tx: storage.Executor, batch: storage.FoldBatch): error?
    local err = flush_opens(tx, batch)
    if not err then err = flush_ends(tx, batch) end
    return err
end

-- open starts an interval for item at seq in the fold's shared batch.
function M.open(tx: storage.Executor, batch: storage.FoldBatch, board_id: string, item_id: string, interval: string, seq: integer, value_key: string, at: string, actor: string, change: { before: string }?): error?
    local err = flush_ends(tx, batch)
    if err then return err end
    batch.intervals = batch.intervals or {}
    batch.intervals[#batch.intervals + 1] = { board_id, item_id, interval, seq, value_key, at, actor,
        change and 1 or 0, change and change.before or sql.NULL }
    return nil
end

-- close ends the open interval of an item, when it has one.
function M.close(tx: storage.Executor, batch: storage.FoldBatch, board_id: string, item_id: string, interval: string, at: string, change: { seq: integer, actor: string }?): error?
    local err = M.flush(tx, batch)
    if err then return err end
    if change then
        local _, close_err = repository.close_change(tx, board_id, item_id, interval, at, change.seq, change.actor)
        return close_err
    end
    local _, close_err = repository.close(tx, board_id, item_id, interval, at)
    return close_err
end

-- shift ends the open interval and starts the next one.
function M.shift(tx: storage.Executor, batch: storage.FoldBatch, board_id: string, item_id: string, interval: string, seq: integer, value_key: string, at: string, actor: string, before: string): error?
    local err = M.close(tx, batch, board_id, item_id, interval, at)
    if err then return err end
    return M.open(tx, batch, board_id, item_id, interval, seq, value_key, at, actor, { before = before })
end

-- close_item ends every open interval of the item's lifecycle event.
function M.close_item(tx: storage.Executor, batch: storage.FoldBatch, item_id: string, at: string): error?
    local err = flush_opens(tx, batch)
    if err then return err end
    batch.interval_ends = batch.interval_ends or {}
    batch.interval_ends[#batch.interval_ends + 1] = { item_id, at }
    return nil
end

return M
