-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local defaults=require("defaults")
-- Term merge job: finishes a merge whose references outnumbered what its
-- command rewrote. It repeats the merge command as the actor who asked, with
-- that actor's source, in batches until no value references the retired
-- term, then drops the pending merge row.
local budget = require("budget")
local consts = require("consts")
local database = require("database")
local merge_repo = require("merge_repo")
local product_commands = require("product_commands")
local types = require("types")

local M = {}

type Payload = { catalog_id: string?, vocabulary: string?, from: string?, into: string? }
type Input = types.JobInput<Payload>
type BatchInput = { catalog_id: string, vocabulary: string, from: string, into: string, source: string?, deadline: string?,trace_context: types.TraceContext? }
type RunResult = types.SelfCompleted | { merged: boolean }

-- The asking actor rewrites one batch of references.
function M.batch(input: BatchInput): (types.JobBatchResult?, error?)
    local deadline, derr = budget.deadline(input.deadline)
    if derr then return nil, derr end
    local out, err = product_commands.apply(input.catalog_id, { source = input.source,trace_context=input.trace_context,
        items = { { term_merge = { vocabulary = input.vocabulary, from = input.from, into = input.into } } } }, deadline)
    if err or not out then return nil, err end
    local first = out.outcomes[1]
    if not first or first.outcome ~= "updated" then
        local message = first and first.findings and first.findings[1] and first.findings[1].message or "merge command refused"
        return nil, errors.new({ kind = errors.INVALID, retryable = false, message = "term merge stopped: " .. tostring(message), details = { code = "term_merge_refused", findings = first and first.findings } })
    end
    return { done = (first.deferred or 0) == 0 }, nil
end

function M.run(input: Input): (RunResult?, error?)
    local job = input.job
    local payload = input.payload or {}
    local catalog_id, vocabulary, from = payload.catalog_id, payload.vocabulary, payload.from
    if not job or type(catalog_id) ~= "string" or type(vocabulary) ~= "string" or type(from) ~= "string" then
        return nil, errors.new({ kind = errors.INVALID, retryable = false, message = "term merge job is malformed", details = { code = "term_merge_job_invalid" } })
    end
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local pending, perr = database.with_db(function(db)
        return merge_repo.get(db, catalog_id, vocabulary, from)
    end)
    if perr then return nil, perr end
    if not pending then return { merged = true }, nil end
    local deadline, deadline_err = budget.deadline(job.deadline)
    if deadline_err or not deadline then return nil, deadline_err end
    local result, run_err = budget.run(job, deadline, operating, pending.identity, consts.MERGE_BATCH, consts.MERGE_OWNER,
        { catalog_id = catalog_id, vocabulary = vocabulary, from = from, into = pending.into, source = pending.source,
            trace_context = pending.trace_context, deadline = job.deadline }, { merged = true })
    if run_err then return nil, run_err end
    if result and (result :: { merged: boolean? }).merged then
        local _, err = database.with_db(function(db)
            return merge_repo.delete(db, catalog_id, vocabulary, from)
        end)
        if err then return nil, err end
    end
    return result, nil
end

return M
