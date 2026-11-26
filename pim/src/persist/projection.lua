-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_fold = require("catalog_fold")
local consts = require("consts")
local database = require("database")
local jobs = require("jobs")
local logger = require("logger"):named("kickside.pim.persist.projection")
local persist_types = require("persist_types")
local types = require("types")

local M = {}
type Output = { body: unknown, last_seq: integer }

local function wake(catalog_id: string, job_id: string)
    local result, err = jobs.wake_job(job_id, { control = true, ensure_due = true })
    if err or not result then
        logger:warn("catalog job wake failed", { catalog_id = catalog_id, job_id = job_id, error = err and tostring(err) or "missing result" })
    end
end

function M.run(raw: unknown): (Output?, error?)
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
    local folded, err = database.with_tx("projection", function(tx: persist_types.Transaction, dialect: string): (catalog_fold.FoldResult?, error?)
        return catalog_fold.fold(tx, dialect, catalog_id, input.events or {}, to_seq, consts.LIMITS.fold_rows, receipt_days)
    end)
    if err or not folded then return nil, err end
    if folded.rebuild_job then wake(catalog_id, folded.rebuild_job) end
    for _, job in ipairs(folded.jobs) do wake(catalog_id, job) end
    return { body = input.projection and input.projection.body or {}, last_seq = folded.last_seq }, nil
end

return M
