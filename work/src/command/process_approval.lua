-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local plan_rules = require("plan_rules")
local consts = require("consts")
local process = require("process")
local approvals = require("approvals")
local M = require("prepare_context")
local context = require("process_context")
local types = require("types")
local domain = require("domain")
local H = {}
local locate, done, settle = context.locate, context.done, context.settle

function H.plan(ctx: types.PrepareContext, op: domain.Op): domain.OpPlan
    local target, err = locate(ctx, op)
    if not target then return err :: domain.OpPlan end
    local item: domain.StateItem = target.item
    local p: domain.Process = target.definition
    local state: domain.State = target.state
    if state.kind ~= "gate" then return plan_rules.invalid("approval_gate_required", "approval requires an approval gate") end
    local release = state.release_when :: domain.Release
    local rule = release.approvals
    if not rule then return plan_rules.invalid("approval_gate_required", "approval requires an approval gate") end
    if op.visit ~= item.visit then return plan_rules.invalid("approval_visit_mismatch", "approval visit differs from the current visit") end
    local work = item.work :: domain.ProcessData
    local refusal, aerr = approvals.check(rule, item, ctx.actor, ctx.board, target.model)
    if aerr then return plan_rules.failed(aerr) end
    if refusal then return plan_rules.result("denied", plan_rules.item_group(item.item_id), refusal.code, refusal.message) end
    local decision = op.decision
    if decision == nil then decision = "approve" end
    if decision ~= "approve" and decision ~= "reject" then return plan_rules.invalid("approval_decision_invalid", "decision is approve or reject") end
    work.approvals = work.approvals or {}
    if work.approvals[ctx.actor] == decision then return done(ctx, item, plan_rules.item_group(item.item_id), {}) end
    work.approvals[ctx.actor] = decision
    local events = { plan_rules.event(consts.EVENTS.APPROVAL_RECORDED, plan_rules.item_group(item.item_id), { item = item.item_id, gate = item.state, visit = item.visit, decision = decision }) }
    item.version = item.version + 1
    if decision == "reject" then
        work.rejected = true
        for _, t in ipairs(process.leaving(p, item.state, false)) do
            if t.id == "reject" then return context.record(ctx, item, target.model, t.id, events) end
        end
    end
    return settle(ctx, item, events, p, target.model)
end

return H
