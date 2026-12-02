-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local schema_repo = require("schema_repo")
local conditions = require("conditions")
local plan_rules = require("plan_rules")
local process = require("process")
local flow = require("flow")
local guards = require("guards")
local operands = require("operands")
local search = require("search")
local M = require("prepare_context")
local types = require("types")
local domain = require("domain")
local C = {}
local hooks = { operands = operands.prepare, search = search.predicate }

function C.run(ctx: types.PrepareContext, recorded: domain.Model): domain.Run
    local function check(item: domain.Item, where: unknown): (boolean, error?)
        return conditions.check(ctx.db, ctx.board, recorded, item, where, ctx.actor, ctx.dialect,
            { items = ctx.items, links = ctx.links }, function() ctx.head_guard = ctx.board.applied_seq end, hooks)
    end
    local run: domain.Run = { actor = ctx.actor, at = ctx.now, principal = ctx.principal, principal_error = ctx.principal_error,
        check = check, guard = guards.evaluate, budget = ctx.auto }
    return run
end

function C.done(ctx: types.PrepareContext, item: domain.StateItem, group: string, events: { domain.Event }): domain.OpPlan
    process.sync(item)
    return M.done(ctx, item.root or item, group, events)
end

function C.settle(ctx: types.PrepareContext, item: domain.StateItem, events: { domain.Event }, p: domain.Process, model: domain.Model): domain.OpPlan
    process.sync(item)
    item = item.root or item
    local settled, finding, err = flow.settle(ctx.board, item, p, model, C.run(ctx, model))
    if err then return plan_rules.failed(err) end
    if finding then return plan_rules.refused(plan_rules.item_group(item.item_id), finding) end
    for _, e in ipairs(settled or {}) do events[#events + 1] = e end
    return C.done(ctx, item, plan_rules.item_group(item.item_id), events)
end

function C.take(ctx: types.PrepareContext, item: domain.StateItem, p: domain.Process, id: string, events: { domain.Event }, model: domain.Model): domain.OpPlan?
    local transition: domain.Transition? = nil
    for _, t in ipairs(process.leaving(p, item.state, false)) do if t.id == id then transition = t end end
    if not transition then return plan_rules.invalid("process_transition_missing", "state has no transition " .. id) end
    local run = C.run(ctx, model)
    local allowed, err = run.check(item, transition.when)
    if err then return plan_rules.failed(err) end
    if not allowed then return plan_rules.result("denied", plan_rules.item_group(item.item_id), "when_failed", "transition condition fails") end
    local admitted, findings, gerr = guards.evaluate(ctx.board, item, transition, transition.guards)
    if gerr then return plan_rules.failed(gerr) end
    if not admitted then return { status = "denied", events = {}, group = plan_rules.item_group(item.item_id), findings = findings } end
    process.sync(item)
    local event, finding, terr = flow.take(ctx.board, item.root or item, transition, {}, false, p, model, item.region, run, events)
    if terr then return plan_rules.failed(terr) end
    if finding then return plan_rules.refused(plan_rules.item_group(item.item_id), finding) end
    events[#events + 1] = event :: domain.Event
    if item.root then
        local refreshed = process.region(item.root, item.region :: string, p)
        item.state, item.work, item.visit, item.version, item.document = refreshed.state, refreshed.work, refreshed.visit, refreshed.version, refreshed.document
    end
    return nil
end

function C.record(ctx: types.PrepareContext, item: domain.StateItem, model: domain.Model, id: string, events: { domain.Event }): domain.OpPlan
    local plan = C.done(ctx, item, plan_rules.item_group(item.item_id), events)
    plan.route = { id = id, region = item.region, model = model }
    return plan
end

function C.route(ctx: types.PrepareContext, item: domain.StateItem, p: domain.Process, id: string, events: { domain.Event }, model: domain.Model): domain.OpPlan
    local refused = C.take(ctx, item, p, id, events, model)
    if refused then return refused end
    return C.settle(ctx, item, events, p, model)
end

function C.locate(ctx: types.PrepareContext, op: domain.Op, retained: boolean?): (types.ProcessTarget?, domain.OpPlan?)
    local found, perr = M.locate(ctx, op.item)
    if not found then return nil, perr end
    if found.life ~= "live" and not retained then return nil, plan_rules.invalid("item_trashed", "process commands require a live item") end
    local conflict = plan_rules.stale(op, found)
    if conflict then return nil, conflict end
    local model, err = schema_repo.process_model(ctx.db, ctx.board, found)
    if err or not model then return nil, plan_rules.failed(err :: error) end
    local p = model.processes[model.item_types[found.type].process]
    local item: domain.StateItem = found
    if op.visit then
        local target = process.for_visit(found, op.visit, p)
        if target then item = target end
    end
    local state = process.state_of(p :: domain.Process, item.state)
    if not state then return nil, plan_rules.invalid("process_state_missing", "recorded process has no active state") end
    return { model = model, item = item, definition = p :: domain.Process, state = state }, nil
end

function C.advance(ctx: types.PrepareContext, op: domain.Op): domain.OpPlan
    local target, err = C.locate(ctx, op)
    if not target then return err :: domain.OpPlan end
    return C.settle(ctx, target.item, {}, target.definition, target.model)
end

return C
