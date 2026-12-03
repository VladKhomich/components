-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_fold = require("catalog_fold")
local database = require("database")
local jobs = require("jobs")
local narrow = require("narrow")
local persist_types = require("persist_types")
local types = require("types")

local M = {}

function M.run(raw: unknown): (persist_types.Output?, error?)
    local input = raw :: types.ProjectionInput
    local catalog_id = type(raw) == "table" and input.thread_id or nil
    if type(catalog_id) ~= "string" or catalog_id == "" then
        return nil, errors.new({ details = { code = "projection_input_invalid" }, kind = errors.INVALID, message = "projection input missing thread_id" })
    end
    local to_seq = type(input.range) == "table" and math.tointeger(input.range.to_seq) or nil
    if not to_seq then
        return nil, errors.new({ details = { code = "projection_input_invalid" }, kind = errors.INVALID, message = "projection input missing range" })
    end
    local receipt_days, retention_err = database.receipt_days()
    if retention_err or not receipt_days then return nil, retention_err end
    local folded, err = database.with_tx("projection", function(tx: persist_types.Transaction, dialect: string): (persist_types.FoldResult?, error?)
        return catalog_fold.fold(tx, dialect, catalog_id, input.events or {}, to_seq, types.LIMITS.fold_rows, receipt_days)
    end)
    if err or not folded then return nil, err end
    -- An overlapping range can replay a commit whose Jobs notification fails.
    local from_seq = narrow.int(input.range.from_seq)
    if folded.rebuild_job or #folded.jobs > 0 or (from_seq and from_seq <= folded.prior_seq) then
        local _, nudge_err = jobs.nudge_workers()
        if nudge_err then return nil, nudge_err end
    end
    return { body = input.projection and input.projection.body or {}, last_seq = folded.last_seq }, nil
end

return M
