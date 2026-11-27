-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local storage = require("storage")
-- Board projection worker: folds each prefetched batch in one transaction.
-- Batches can be delivered again before the cursor advances; the fold skips events
-- at or below board.applied_seq, which commits with the folded rows.
local jobs = require("jobs")
local database = require("database")
local materializer = require("materializer")
local types = require("types")
local sql = require("sql")
local consts = require("consts")
local limits = require("limits")

local principals = require("principals")
local M = {}

-- run folds one batch. The projection body is returned untouched: it carries the
-- engine's own configuration.
function M.run(raw: unknown): (storage.ProjectionOutput?, error?)
    -- Core's projection runtime supplies this input; thread and range are checked
    -- because every fold depends on them.
    local input = raw :: storage.ProjectionInput
    local board_id = type(raw) == "table" and input.thread_id or nil
    if type(board_id) ~= "string" or board_id == "" then
        return nil, errors.new({ details = { code = "invalid_projection" }, kind = errors.INVALID, message = "projection input missing thread_id" })
    end
    local to_seq = type(input.range) == "table" and math.tointeger(input.range.to_seq) or nil
    if not to_seq then return nil, errors.new({ details = { code = "invalid_projection" }, kind = errors.INVALID, message = "projection input missing range" }) end
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local db, err = database.open()
    if not db then return nil, err end
    local previous, previous_err = board_repo.get(db, board_id)
    if previous_err then db:release(); return nil, previous_err end
    local compiled = previous and previous.compiled
    for _, event in ipairs(input.events or {}) do
        if event.type == consts.EVENTS.SCHEMA_APPLIED then
            local parsed, err = materializer.decode(event)
            if err then db:release(); return nil, err end
            if parsed and parsed.body.compiled then compiled = parsed.body.compiled end
        end
    end
    local caller: types.AccessCaller? = nil
    local caller_error: error? = nil
    if compiled and #(compiled.plugins or {}) > 0 then caller, caller_error = principals.for_board(board_id, compiled) end
    db:release()
    local folded, fold_err = database.with_tx(function(tx: sql.Transaction, dialect: string): (storage.FoldResult?, error?)
        return materializer.fold(tx, dialect, settings.storage_batch, board_id, input.events or {}, to_seq, consts.LIMITS.fold_rows, caller, caller_error)
    end)
    if fold_err or not folded then return nil, fold_err end
    if folded.plugin_job then
        local _, wake_err = jobs.wake_job(folded.plugin_job, { control = true, ensure_due = true })
        if wake_err then return nil, wake_err end
    end
    if folded.reindex_job then
        local _, wake_err = jobs.wake_job(folded.reindex_job, { control = true, ensure_due = true })
        if wake_err then return nil, errors.wrap(wake_err, "reindex wake failed") end
    end
    if folded.migration_job then
        local _, wake_err = jobs.wake_job(folded.migration_job, { control = true, ensure_due = true })
        if wake_err then return nil, errors.wrap(wake_err, "migration wake failed") end
    end
    if folded.recompute_job then
        local _, wake_err = jobs.wake_job(folded.recompute_job, { control = true, ensure_due = true })
        if wake_err then return nil, errors.wrap(wake_err, "recompute wake failed") end
    end
    if folded.rebalance_job then
        local _, wake_err = jobs.wake_job(folded.rebalance_job, { control = true, ensure_due = true })
        if wake_err then return nil, errors.wrap(wake_err, "rebalance wake failed") end
    end
    return { body = input.projection and input.projection.body or {}, last_seq = folded.last_seq }, nil
end

return M
