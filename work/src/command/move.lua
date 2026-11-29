-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local operation_status = require("operation_status")
local consts = require("consts")
local planner = require("planner")
local writer = require("writer")
local uuid = require("uuid")
local operation_commands = require("operation_commands")
local receipts = require("receipts")
local domain = require("domain")
local peers = require("peers")
local threads = require("threads")
local plugin_lifecycle = require("plugin_lifecycle")
local M = {}
function M.plan(request: domain.MoveRequest): (domain.MovePlan?, error?)
    local plan, err = planner.plan(request)
    if err or not plan then return nil, err end
    local rerr = planner.redact(plan)
    if rerr then return nil, rerr end
    return plan, nil
end
local function surface(owner: domain.OperationRow): (domain.OperationStatus?, error?)
    local status = operation_status.status(owner)
    local plan = owner.data.plan :: domain.MovePlan
    local ids: { string } = {}
    for _, id in ipairs(status.items or {}) do
        local ref, err = peers.reference({ board = plan.to_board, item = id })
        if err then return nil, err end
        if not (ref :: { unavailable: boolean? }).unavailable then ids[#ids + 1] = id end
    end
    if #ids == #(status.items or {}) then return status, nil end
    status.item, status.items = nil, #ids > 0 and ids or nil
    return status, nil
end

function M.start(request: domain.MoveRequest): (domain.OperationStatus?, error?)
    local err = planner.access(request)
    if err then return nil, err end
    local reconcile_err = plugin_lifecycle.reconcile(request.board_id)
    if not reconcile_err then reconcile_err = plugin_lifecycle.reconcile(request.to_board) end
    if reconcile_err then return nil, reconcile_err end
    request.key = request.key or uuid.v4()
    local hashed = receipts.request_hash(request)
    local owner, oerr = operation_commands.get(request.board_id, nil, "move", request.key)
    if oerr then return nil, oerr end
    if owner then
        local aerr = writer.owner_access(owner.board_id, owner.actor_id)
        if aerr then return nil, aerr end
        if owner.request_hash ~= hashed then return nil, receipts.conflict_of() end
    end
    if not owner then
        local plan, perr = planner.plan(request)
        if perr or not plan then return nil, perr end
        if not plan.allowed then return nil, errors.new({ kind = errors.INVALID, message = "move plan is refused", details = { code = plan.findings[1].code, findings = plan.findings } }) end
        local created, cerr = operation_commands.create(request.board_id, "move", request.key, hashed, { plan = plan, request = request }, true)
        if cerr or not created then return nil, cerr end
        owner = created
    end
    local aerr = writer.owner_access(owner.board_id, owner.actor_id)
    if aerr then return nil, aerr end
    local plan = owner.data.plan :: domain.MovePlan
    local writes: { domain.Write } = {}
    for _, item in ipairs(plan.items) do
        local event: domain.Event = { type = consts.EVENTS.MOVE_PREPARED, subject = "i:" .. item.from,
            body = { item = item.from, operation_id = owner.operation_id } }
        writes[#writes + 1] = { group = event.subject, events = { event }, ops = {}, caller_expect = false, expect_head = plan.source_seq }
    end
    local _, perr = writer.system(owner.board_id, "move/" .. owner.operation_id .. "/prepared", writes, {})
    if perr then
        -- The phase append checked for a committed receipt before returning the conflict.
        if threads.mismatch(perr, "head_mismatch") then
            local reject_err = operation_commands.reject_move_prepare(owner)
            if reject_err then return nil, reject_err end
        end
        return nil, perr
    end
    local resumed, rerr = operation_commands.resume(owner)
    if rerr or not resumed then return nil, rerr end
    return surface(resumed)
end
function M.status(request: domain.OperationLocator): (domain.OperationStatus?, error?)
    local owner, err = operation_commands.owner(request, "move")
    if err or not owner then return nil, err end
    return surface(owner)
end
return M
