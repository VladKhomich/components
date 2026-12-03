-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local operation_status = require("operation_status")
local consts = require("consts")
local planner = require("planner")
local writer = require("writer")
local uuid = require("uuid")
local operation_commands = require("operation_commands")
local receipts = require("receipts")
local domain = require("domain")
local access = require("access")
local component = require("component")
local failure = require("failure")
local visibility = require("visibility")
local storage = require("storage")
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
    local planned = status.items or {}
    if #planned == 0 then return status, nil end
    local board_id = (owner.data.plan :: domain.MovePlan).to_board
    local _, access_err = component.validate_access(board_id, component.ACCESS.READ :: integer)
    local admitted, err = failure.authorization(access_err :: error?)
    if err then return nil, err end
    local ids: { string } = {}
    if admitted then
        local result, read_err = access.with_snapshot(board_id, nil,
            function(tx: storage.Executor, board: domain.Board):
                ({ ids: { [string]: boolean }, as_of: integer?, generation: integer? }?, error?)
                local allowed, err = visibility.permitted_items(tx, board, planned)
                if err or not allowed then return nil, err end
                return { ids = allowed }, nil
            end, { admitted = { [board_id] = true }, holders = {} })
        if read_err or not result then return nil, read_err end
        for _, id in ipairs(planned) do if result.ids[id] then ids[#ids + 1] = id end end
    end
    if #ids == #planned then return status, nil end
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
        writes[#writes + 1] = { group = event.subject, events = { event }, ops = {}, expect_head = plan.source_seq }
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
    if (request.move_id == nil) == (request.operation_id == nil) then
        return nil, failure.invalid_code("invalid_operation_locator", "supply exactly one move or pack operation id")
    end
    local owner, err = operation_commands.owner(request, request.operation_id and "pack" or "move")
    if err or not owner then return nil, err end
    return surface(owner)
end
return M
