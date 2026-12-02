-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local planner = require("planner")
local operation_commands = require("operation_commands")
local events = require("events")
local receipts = require("receipts")
local domain = require("domain")
local threads = require("threads")
local job_types = require("job_types")
local M = {}

local function incoming(owner: domain.OperationRow, plan: domain.MovePlan): error?
    local key = "move/" .. owner.operation_id .. "/in"
    local hit, herr = receipts.replay(plan.to_board, key)
    if herr then return herr end
    if hit then return nil end
    plan.allowed, plan.findings = true, {}
    local writes, werr = planner.prepare(plan, owner.operation_id)
    if werr or not writes then return werr end
    if not plan.allowed then return errors.new({ kind = errors.INVALID, message = "move target refuses the plan", details = { code = plan.findings[1].code, findings = plan.findings } }) end
    -- The target head keeps the mapped schema, hierarchy and relation population at its prepared position.
    for _, write in ipairs(writes) do write.expect_head = plan.target_seq end
    local _, aerr = events.system(plan.to_board, key, writes, {}, owner.deadline)
    if aerr and threads.mismatch(aerr) then return job_types.error_with_retryable(aerr, true) end
    return aerr
end

function M.batch(owner: domain.OperationRow): (boolean?, error?)
    if owner.status == "done" then return true, nil end
    local plan = owner.data.plan :: domain.MovePlan
    local request = owner.data.request :: domain.MoveRequest
    local aerr = planner.access(request)
    if aerr then return nil, aerr end
    local source_err = planner.source(plan, request.map)
    if source_err then return nil, source_err end
    local ierr = incoming(owner, plan)
    if ierr then return nil, ierr end
    local writes: { domain.Write } = {}
    for _, item in ipairs(plan.items) do
        local event: domain.Event = { type = consts.EVENTS.ITEM_MOVED_OUT, subject = "i:" .. item.from,
            body = { item = item.from, operation_id = owner.operation_id, old_key = item.old_key, moved_to = { board = plan.to_board, item = item.item } } }
        writes[#writes + 1] = { group = event.subject, events = { event }, ops = {},
            expect_subject = event.subject, expect_version = item.version + 1 }
    end
    local _, oerr = events.system(owner.board_id, "move/" .. owner.operation_id .. "/out", writes, {}, owner.deadline)
    if oerr and threads.mismatch(oerr) then return nil, job_types.error_with_retryable(oerr, true) end
    if oerr then return nil, oerr end
    owner.processed = #plan.items
    owner.counts.applied = #plan.items
    local uerr = operation_commands.update(owner, "done", nil)
    return true, uerr
end
return M
