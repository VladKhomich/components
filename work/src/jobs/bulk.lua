-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work_types = require("work_types")
local apply_ops = require("apply_ops")
local operation_commands = require("operation_commands")
local events = require("events")
local limits = require("limits")
local outcomes = require("outcomes")
local threads = require("threads")
local job_types = require("job_types")
local M = {}
local function publish(owner: work_types.OperationRow, total: integer): (boolean?, error?)
    local status = owner.status == "finishing" and "done" or owner.status
    if owner.status == "finishing" or (owner.counts.applied or 0) > 0 then
        local err = events.progress(owner.board_id, owner.operation_id, "bulk", owner.processed, total, status, owner.counts, owner.deadline)
        if err and threads.mismatch(err) then return nil, job_types.error_with_retryable(err, true) end
        if err then return nil, err end
    end
    if owner.status == "finishing" then
        local uerr = operation_commands.update(owner, "done", nil)
        if uerr then return nil, uerr end
    end
    return owner.status == "done" or owner.status == "cancelled", nil
end
function M.batch(owner: work_types.OperationRow): (boolean?, error?)
    local ids = owner.data.ids :: { string }
    if owner.status == "done" then return true,nil end
    if owner.status == "cancelled" then return publish(owner, #ids) end
    if owner.processed == #ids then
        if owner.status ~= "finishing" then
            local err = operation_commands.update(owner, "finishing", nil)
            if err then return nil, err end
        end
        return publish(owner, #ids)
    end
    local admitted = operation_commands.update(owner, "running", nil)
    if admitted then return nil, admitted end
    if owner.status == "cancelled" then return publish(owner, #ids) end
    local applied_before = owner.counts.applied or 0
    local templates = owner.data.ops_template :: { work_types.Op }
    -- A page's boundaries commit before any chunk. Recovery reuses them even
    -- when the installation changes its throughput settings between attempts.
    local page = owner.data.bulk_page :: {after: integer, through: integer, size: integer}?
    if not page or page.after ~= owner.processed then
        local settings, settings_err = limits.read()
        if settings_err or not settings then return nil, settings_err end
        if #templates > settings.bulk_batch_ops then
            return nil, errors.new({ kind = errors.INVALID, message = "bulk template exceeds bulk_batch_ops", details = { code = "bulk_template_limit" } })
        end
        page = {after=owner.processed, through=math.min(owner.processed+settings.bulk_batch_items,#ids), size=settings.bulk_batch_ops//#templates}
        owner.data.bulk_page = page
        local frozen = operation_commands.update(owner,"running",nil,true)
        if frozen then return nil,frozen end
        if owner.status == "cancelled" then return publish(owner,#ids) end
    end
    local through, size = page.through, page.size
    for first = owner.processed + 1, through, size do
        local ops: { work_types.Op } = {}
        for i = first, math.min(first + size - 1, through) do
            for _, template in ipairs(templates) do
                local op: { [string]: unknown } = {}
                for k, v in pairs(template :: { [string]: unknown }) do op[k] = v end
                op.item = ids[i]
                ops[#ops + 1] = op :: work_types.Op
            end
        end
        local result, err = apply_ops.apply({ board_id = owner.board_id, ops = ops, mode = "independent", source = "bulk",
            key = "bulk/" .. owner.operation_id .. "/" .. owner.processed .. "/" .. first }, owner.deadline)
        if err or not result then return nil, err end
        for _, outcome in ipairs(result.outcomes) do
            if outcome.status == "conflict" then
                local refusal = outcomes.error(outcome.status, outcome.findings, outcome.error)
                if refusal and threads.mismatch(refusal) then return nil, job_types.error_with_retryable(refusal, true) end
            end
            owner.counts[outcome.status] = (owner.counts[outcome.status] or 0) + 1
        end
    end
    owner.processed = through
    local changed = (owner.counts.applied or 0) > applied_before
    local finished = through == #ids
    local err = operation_commands.update(owner, finished and "finishing" or "running", nil)
    if err then return nil, err end
    if changed or finished then return publish(owner, #ids) end
    return owner.status == "cancelled", nil
end
return M
