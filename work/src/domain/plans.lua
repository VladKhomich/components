-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local types = require("types")
local M = {}

M.FREE = "free"
local FREE = M.FREE

function M.finding(code: string, message: string, field: string?): types.Finding
    return { code = code, message = message, field = field }
end

-- group_of assigns every outcome to the subject its request addresses.
function M.group_of(op: types.Op): string
    if op.op == "rank" then return FREE end
    if op.op == "comment" then return op.comment and ("c:" .. op.comment) or FREE end
    if op.item and op.op ~= "create" then return "i:" .. op.item end
    return FREE
end

function M.result(status: string, group: string, code: string?, message: string?, field: string?): types.OpPlan
    local plan: types.OpPlan = { status = status, events = {}, group = group }
    if code and message then plan.findings = { M.finding(code, message, field) } end
    return plan
end

function M.refused(group: string, f: types.Finding): types.OpPlan
    return M.result("invalid", group, f.code, f.message, f.field)
end

function M.invalid(code: string, message: string, field: string?): types.OpPlan
    return M.result("invalid", FREE, code, message, field)
end

function M.failed(err: error): types.OpPlan
    local kind = err:kind()
    local status = kind == errors.PERMISSION_DENIED and "denied" or kind == errors.INVALID and "invalid" or "unavailable"
    local details = err:details() or {}
    local plan = M.result(status, FREE, type(details.code) == "string" and details.code or tostring(kind), err:message())
    plan.error = { kind = err:kind(), message = err:message(), retryable = err:retryable(), details = err:details() } :: types.CommandError
    return plan
end

function M.item_group(item_id: string): string
    return "i:" .. item_id
end

function M.event(event_type: string, subject: string, body: types.EventBody): types.Event
    return { type = event_type, subject = subject, body = body }
end

function M.reservation(item: types.Item): error?
    if item.move_id then return errors.new({ kind = errors.CONFLICT, message = "item has a prepared board move", details = { code = "item_move_pending" } }) end
    return nil
end

function M.depth_of(path: string): integer
    local _, slashes = path:gsub("/", "")
    return slashes - 1
end

-- expected checks a caller-supplied expect_version against the item's version at this
-- point of the command; a stale one is the caller's conflict.
function M.stale(op: types.Op, item: types.Item): types.OpPlan?
    if op.expect_version ~= nil and op.expect_version ~= item.version then
        local plan = M.result("conflict", M.item_group(item.item_id), "version_mismatch",
            "item " .. item.item_id .. " is at version " .. item.version)
        plan.item = item.item_id
        plan.version = item.version
        return plan
    end
    return nil
end

function M.parent_allowed(item_type: types.ItemType, parent_type: string?): boolean
    if #item_type.parent_types == 0 then return parent_type == nil end
    for _, allowed in ipairs(item_type.parent_types) do
        if allowed == (parent_type or false) then return true end
    end
    return false
end

function M.parent_violation(item_type: types.ItemType, parent: types.Item?): types.OpPlan?
    if parent and parent.life ~= "live" then return M.invalid("parent_trashed", "parent " .. parent.item_id .. " is in the trash", "parent") end
    if not M.parent_allowed(item_type, parent and parent.type) then
        if not parent then return M.invalid("parent_required", "item type " .. item_type.id .. " requires a parent", "parent") end
        return M.invalid("parent_type", "item type " .. item_type.id .. " cannot sit under " .. parent.type, "parent")
    end
    if parent and M.depth_of(parent.path) + 1 > consts.LIMITS.depth then
        return M.invalid("depth", "hierarchy is limited to " .. consts.LIMITS.depth .. " levels", "parent")
    end
    return nil
end

-- writes groups the planned events into appends: ops without an existing subject
-- share one write, every existing item or comment gets its own with the
-- version it expects.
function M.writes(plans: { types.OpPlan }, indices: { integer }, ops: { types.Op }): { types.Write }
    local out: { types.Write } = {}
    local by_group: { [string]: types.Write } = {}
    for _, i in ipairs(indices) do
        local plan = plans[i]
        if #plan.events > 0 then
            local write = by_group[plan.group]
            if not write then
                write = { group = plan.group, events = {}, ops = {}, caller_expect = false }
                if plan.group ~= FREE then
                    write.expect_subject = plan.group
                    write.expect_version = plan.expected
                end
                by_group[plan.group] = write
                out[#out + 1] = write
            end
            if plan.head then write.expect_head = plan.head end
            if plan.schema_version ~= nil then write.expect_schema_version = plan.schema_version end
            if plan.guards then
                write.guards = write.guards or {}
                for subject, version in pairs(plan.guards) do write.guards[subject] = version end
            end
            local caller_version = ops[i].op == "comment" and ops[i].expect_comment_version or ops[i].expect_version
            if caller_version ~= nil and write.expect_subject and #write.ops == 0 then
                write.caller_expect = true
            end
            for _, e in ipairs(plan.events) do write.events[#write.events + 1] = e end
            write.ops[#write.ops + 1] = i
        end
    end
    for _, write in ipairs(out) do
        write.ops = {}
        for _, i in ipairs(indices) do
            if M.group_of(ops[i]) == write.group then write.ops[#write.ops + 1] = i end
        end
    end
    return out
end

return M
