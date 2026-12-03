-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local work_types = require("work_types")
local jobs = require("jobs")
local identity = require("identity")
local operation_commands = require("operation_commands")
local clock = require("clock")
local deadline = require("deadline")
local bulk = require("bulk")
local move = require("move")
local pack = require("pack")
local types = require("types")
local writer = require("writer")
local job_types = require("job_types")
local limits = require("limits")
local M = {}
local function owner(input: work_types.OperationLocator): (work_types.OperationRow?, error?)
    local out, oerr = operation_commands.get(input.board_id, input.operation_id, nil, nil)
    if oerr then return nil, oerr end
    if not out then return nil, errors.new({ kind = errors.NOT_FOUND, message = "operation owner is absent", details = { code = "operation_not_found" } }) end
    return out, nil
end
function M.batch(input: work_types.OperationLocator): (boolean?, error?)
    local until_at, derr = deadline.bound(input.deadline)
    if derr or not until_at then return nil, derr end
    local out, err = owner(input)
    if err or not out then return nil, err end
    if writer.actor_id() ~= out.actor_id then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "operation executes under its captured identity", details = { code = "operation_identity_mismatch" } })
    end
    out.deadline = until_at
    if out.kind == "bulk" then return bulk.batch(out) end
    if out.kind == "pack" then return pack.batch(out) end
    return move.batch(out)
end
function M.run(input: types.Input): (unknown, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local until_at, derr = deadline.bound(input.job.deadline)
    if derr or not until_at then return nil, derr end
    for _ = 1, settings.operation_batches_per_run do
        if clock.passed(until_at, time.now()) then break end
        local valid, lerr = jobs.lease_valid(input.job.id, { token = input.job.lease_token, execution_seq = input.job.execution_seq })
        if lerr then return nil, lerr end
        if not valid then return { self_completed = true }, nil end
        local out, err = owner(input.payload)
        if err or not out then return nil, err end
        local selected, ierr = identity.from_row(out.actor_id, out.actor_context)
        if ierr then return nil, ierr :: error end
        input.payload.deadline = input.job.deadline
        local done, berr = identity.run_as(selected, "kickside.work.jobs:operation_batch", input.payload,
            { deferred_owner = "kickside.work.jobs:" .. out.kind })
        if berr then
            local batch_err = berr :: error
            if batch_err:kind() == errors.CONFLICT and (batch_err:details() or {}).code == "head_changed" then
                batch_err = job_types.error_with_retryable(batch_err, true)
            end
            local permanent = job_types.is_deterministic_kind(batch_err:kind())
                or ((out.kind == "pack" or batch_err:kind() == errors.INTERNAL) and batch_err:retryable() == false)
            local current, cerr = owner(input.payload)
            if cerr or not current then return nil, cerr end
            local details = batch_err:details() or {}
            local code = details.code or (out.kind == "pack" and details.reason or nil)
            local rerr = operation_commands.update(current, permanent and "failed" or "running", code :: string?)
            if rerr then return nil, rerr end
            return nil, batch_err
        end
        if done then return { record = { status = "completed" } }, nil end
    end
    local completion, err = jobs.complete(input.job.id, { token = input.job.lease_token, execution_seq = input.job.execution_seq }, { rearm = clock.timestamp(time.now()) })
    if err then return nil, err end
    return { self_completed = true, completion = completion }, nil
end
return M
