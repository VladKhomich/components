-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_fold = require("catalog_fold")
local database = require("database")
local jobs = require("jobs")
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
    -- A replay can follow a committed fold whose Jobs notification fails.
    local _, nudge_err = jobs.nudge_workers()
    if nudge_err then return nil, nudge_err end
    return { body = input.projection and input.projection.body or {}, last_seq = folded.last_seq }, nil
end

return M
