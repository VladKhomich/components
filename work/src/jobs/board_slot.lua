-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Board slots share identity validation, leases, dispatch and immediate rearm.
local time = require("time")
local jobs = require("jobs")
local component = require("component")
local execution_identity = require("execution_identity")
local clock = require("clock")
local failures = require("failures")
local slots = require("slots")
local types = require("types")
local domain = require("domain")
local limits = require("limits")
local M = {}

local function run(input: types.SlotInput, config: types.Slot): (types.MigrationResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local job, board_id = input.job, input.payload and input.payload.board_id
    local migration = config.kind == "migration"
    local retryable: boolean? = nil
    if migration then retryable = false end
    if not job or type(board_id) ~= "string" then
        return nil, errors.new({ details = { code = "invalid_request" }, kind = errors.INVALID,
            retryable = retryable, message = config.kind .. " job is malformed" })
    end
    local context, cerr = component.get_private_context(board_id)
    local identity = context and (context :: domain.JsonObject)[execution_identity.CONTEXT_KEY]
    local ierr: error? = cerr :: error?
    if migration and (cerr or not context) then
        ierr = errors.wrap(cerr or errors.new({ kind = errors.INTERNAL, retryable = false,
            message = "operation returned no result", details = { code = "internal" } }), "board identity read failed")
    elseif not ierr then
        if identity == nil then
            ierr = errors.new({ details = { code = "invalid_request" }, kind = errors.INVALID,
                retryable = retryable, message = "board holds no execution identity" })
        else
            local _, verr = execution_identity.validate(identity)
            ierr = verr :: error?
            if migration and ierr then ierr = errors.wrap(ierr, "board execution identity is invalid") end
        end
    end
    if ierr then return nil, failures.record(board_id, job.id, config.kind, ierr) end
    if config.kind == "reindex" or config.kind == "recompute" then
        local pending, err = failures.rebuild_pending(board_id, config.kind)
        if err then return nil, err end
        if not pending then
            -- Retention can remove completed rebuild demand before publication retries.
            local publish_err = failures.publish(board_id)
            if publish_err then return nil, publish_err end
            return {}, nil
        end
    end
    local rerr = failures.status(board_id, job.id, "running", nil)
    if rerr then return nil, rerr end
    local lease: types.JobLease = { token = job.lease_token, execution_seq = job.execution_seq }
    for _ = 1, settings[config.batches] do
        local valid, lerr = jobs.lease_valid(job.id, lease)
        if lerr then return nil, lerr end
        if not valid then return { self_completed = true }, nil end
        local out, berr = execution_identity.run_as(identity, config.batch_id,
            { board_id = board_id, deadline = job.deadline, trace_context = input.payload and input.payload.trace_context },
            { deferred_owner = config.owner, execution_root = board_id })
        if berr then return nil, failures.record(board_id, job.id, config.kind, berr :: error) end
        local batch = out :: types.BoardBatchResult
        if migration and batch.candidates == 0 then
            if (batch.stranded or 0) > 0 then
                local err = errors.new({ kind = errors.INVALID, retryable = false,
                    message = batch.stranded .. " items hold a state the process neither declares nor maps",
                    details = { code = "migration_stranded", count = batch.stranded } })
                return nil, failures.record(board_id, job.id, config.kind, err)
            end
            local werr = failures.status(board_id, job.id, "done", nil)
            if werr then return nil, werr end
            return { migrated = true }, nil
        elseif not migration and batch.done then
            if config.kind == "rebalance" then
                local werr = failures.status(board_id, job.id, "done", nil)
                if werr then return nil, werr end
            end
            return {}, nil
        end
    end
    local completion, err = jobs.complete(job.id, lease, { rearm = clock.timestamp(time.now()) })
    if err then return nil, err end
    return { self_completed = true, completion = completion }, nil
end

function M.migrate(input: types.SlotInput): (types.MigrationResult?, error?) return run(input, slots.migration) end
function M.rebalance(input: types.SlotInput): (types.MigrationResult?, error?) return run(input, slots.rebalance) end
function M.recompute(input: types.SlotInput): (types.MigrationResult?, error?) return run(input, slots.recompute) end
function M.reindex(input: types.SlotInput): (types.MigrationResult?, error?) return run(input, slots.reindex) end
function M.plugins(input: types.SlotInput): (types.MigrationResult?, error?) return run(input, slots.plugins) end

return M
