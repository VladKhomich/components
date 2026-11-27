-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Job batches reserve their command budget inside the enclosing deadline.
local time = require("time")
local clock = require("clock")
local types = require("types")
local jobs = require("jobs")
local component = require("component")
local execution_identity = require("execution_identity")
local failure = require("failure")
local M = {}
function M.deadline(raw: string?): (types.Deadline?, error?)
    if not raw then return nil, errors.new({ kind = errors.INVALID, message = "job deadline is required", details = { code = "job_deadline_required" } }) end
    local instant, err = time.parse(time.RFC3339, raw, time.utc)
    if err then return nil, errors.new({ kind = errors.INVALID, message = "job deadline must be RFC3339", cause = err, details = { code = "job_deadline_invalid" } }) end
    return { at = raw, ns = instant:unix_nano() }, nil
end
function M.enough(deadline: types.Deadline, milliseconds: integer): boolean
    return time.now():unix_nano() + milliseconds * time.MILLISECOND < deadline.ns
end
function M.lease(job: types.Job): types.Lease
    return { token = job.lease_token, execution_seq = job.execution_seq }
end
function M.identity(catalog_id: string): (unknown, error?)
    local context, err = component.get_private_context(catalog_id)
    if err then return nil, failure.coded(err, "catalog_identity_unavailable") end
    local identity = context and (context :: types.JsonObject)[execution_identity.CONTEXT_KEY]
    if not identity then
        return nil, errors.new({ kind = errors.NOT_FOUND, retryable = false,
            message = "catalog holds no execution identity", details = { code = "catalog_identity_absent" } })
    end
    local _, invalid = execution_identity.validate(identity)
    if invalid then return nil, failure.coded(invalid :: error, "catalog_identity_invalid") end
    return identity, nil
end

-- Each batch runs under its declared actor and the job's current lease.
function M.run<T>(job: types.Job, deadline: types.Deadline, operating: types.Policy,
    identity: unknown, binding: string, owner: string, payload: types.JsonObject,
    finished: T, wake: boolean?): (T | types.SelfCompleted | nil, error?)
    local lease = M.lease(job)
    for _ = 1, operating.job_batches do
        if not M.enough(deadline, operating.command_deadline_ms) then break end
        local valid, lease_err = jobs.lease_valid(job.id, lease)
        if lease_err then return nil, failure.coded(lease_err, "job_lease_failed") end
        if not valid then return { self_completed = true }, nil end
        local out, err = execution_identity.run_as(identity, binding, payload,
            { deferred_owner = owner, execution_root = payload.catalog_id })
        if err then return nil, failure.coded(err :: error, "job_batch_failed") end
        if (out :: types.JobBatchResult).done then return finished, nil end
    end
    if wake then
        local _, err = jobs.wake_job(job.id, { control = true })
        if err then return nil, failure.coded(err, "job_rearm_failed") end
        return finished, nil
    end
    local completion, err = jobs.complete(job.id, lease, { rearm = clock.now() })
    if err then return nil, failure.coded(err, "job_rearm_failed") end
    return { self_completed = true, completion = completion :: types.Completion? }, nil
end

return M
