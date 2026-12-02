-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
-- Board projection worker: folds each prefetched batch in one transaction.
-- Batches can be delivered again before the cursor advances; the fold skips events
-- at or below board.applied_seq, which commits with the folded rows.
local jobs = require("jobs")
local logger = require("logger")
local database = require("database")
local board_fold = require("board_fold")
local sql = require("sql")
local consts = require("consts")
local limits = require("limits")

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
    local folded, fold_err = database.with_tx(function(tx: sql.Transaction, dialect: string): (storage.FoldResult?, error?)
        return board_fold.fold(tx, dialect, settings.storage_batch, board_id, input.events or {}, to_seq, consts.LIMITS.fold_rows)
    end)
    if fold_err or not folded then return nil, fold_err end
    local wakes = { folded.plugin_job or "", folded.reindex_job or "", folded.migration_job or "",
        folded.recompute_job or "", folded.rebalance_job or "" }
    for _, job_id in ipairs(wakes) do
        if job_id ~= "" then
            local _, wake_err = jobs.wake_job(job_id, { control = true, ensure_due = true })
            if wake_err then
                logger:warn("Work projection job wake failed", { board_id = board_id, job_id = job_id, error = tostring(wake_err) })
            end
        end
    end
    return { body = input.projection and input.projection.body or {}, last_seq = folded.last_seq }, nil
end

return M
