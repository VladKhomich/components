-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local database = require("database")
local defaults = require("defaults")
local domain = require("domain")
local failure = require("failure")
local plan_rules = require("plan_rules")
local prepare = require("prepare")
local receipts = require("receipts")
local trim = require("text").trim
local types = require("types")
local writer = require("writer")
local transitions = require("transitions")
local values = require("values")

local M = {}

function M.apply(request: domain.ApplyRequest, boundary: domain.Deadline?): (domain.ApplyResult?, error?)
    local mode = request.mode or "atomic"
    if mode ~= "atomic" and mode ~= "independent" then return nil, failure.invalid("mode must be atomic or independent") end
    if request.expected_head ~= nil and (mode ~= "atomic" or math.tointeger(request.expected_head) == nil or request.expected_head < 0) then
        return nil, failure.invalid("expected_head requires atomic mode and a nonnegative board head")
    end
    local generation = request.expected_generation
    if generation ~= nil and (mode ~= "atomic" or math.tointeger(generation) == nil or generation < 0) then
        return nil, failure.invalid("expected_generation requires atomic mode and a nonnegative generation")
    end
    if request.replay_only and (mode ~= "atomic" or request.key == nil) then
        return nil, failure.invalid("replay_only requires an atomic command key")
    end
    if #request.ops == 0 then return nil, failure.invalid("ops required") end
    if #request.ops > consts.LIMITS.ops then return nil, failure.invalid("an apply takes at most " .. consts.LIMITS.ops .. " ops") end
    local key = request.key
    if key ~= nil and (key == "" or #key > 255) then return nil, failure.invalid("key is 1 to 255 characters") end
    local transition: domain.Op?
    for _, op in ipairs(request.ops) do
        if op.input ~= nil then
            if #request.ops ~= 1 or mode ~= "atomic" or not key or request.expected_head == nil
                or op.op ~= "transition" or not op.item or not op.transition then
                return nil, failure.invalid("preparer input requires one atomic transition with an expected head and key")
            end
            for field in pairs(op) do
                if field ~= "op" and field ~= "item" and field ~= "transition" and field ~= "input" and field ~= "expect_version" then
                    return nil, failure.invalid("unsupported prepared transition option " .. field)
                end
            end
            if #values.canonical(op.input) > 65536 then return nil, failure.invalid("preparer input exceeds 65,536 canonical bytes") end
            transition = op
        end
    end
    local source = request.source or "api"
    local board_id = trim(request.board_id)
    local groups: { string }? = nil
    if mode == "independent" then
        groups = {}
        for i, op in ipairs(request.ops) do groups[i] = plan_rules.group_of(op) end
    end
    local command: types.Command = {
        board_id = board_id ~= "" and board_id or nil, access = writer.write_access(),
        trace_kind = "work.apply", key = key, namespace = "apply",
        fingerprint = receipts.apply_hash(request, mode, request.ops, source),
        source = source, origin = request.origin, trace_context = request.trace_context, groups = groups,
        expected_head = request.expected_head, replay_only = request.replay_only, deadline = boundary,
    }
    local settings: domain.Policy?
    return writer.run(command, function(ctx: types.PlanContext): (types.WritePlan?, error?)
        if not settings then
            local selected, err = defaults.read()
            if not selected then return nil, err end
            settings = selected
        end
        local ops = request.ops
        local authority: types.TransitionAuthority?
        if transition then
            local expanded, admitted, err = transitions.prepare(ctx, transition, generation)
            if not expanded then return nil, err end
            ops, authority = expanded, admitted
        end
        local indices = ctx.indices
        if not indices then
            indices = {}
            for i = 1, #ops do indices[i] = i end
        end
        local plans: { domain.OpPlan }
        local board, plan_err = database.with_db(function(db): (domain.Board?, error?)
            local selected, built, err = prepare.read(db, ctx.board_id, ops, indices, ctx.actor, ctx.at,
                settings :: domain.Policy, ctx.deadline, ctx.keyed, authority, generation)
            plans = built
            return selected, err
        end)
        if plan_err then return nil, plan_err end
        if not board then return nil, errors.new({ details = { code = "board_schema_missing" }, kind = errors.NOT_FOUND, message = "board has no schema" }) end
        local outcomes: { domain.Outcome } = {}
        local refused = false
        for _, i in ipairs(indices) do
            local plan = plans[i]
            outcomes[i] = { op = i, status = plan.status, item = plan.item, version = plan.version,
                comment = plan.comment, findings = plan.findings, error = plan.error }
            if plan.status ~= "applied" and plan.status ~= "unchanged" then refused = true end
        end
        return { as_of = board.applied_seq, audit = board.compiled.policy.audit, fence_head = generation ~= nil,
            outcomes = outcomes, refused = refused, writes = plan_rules.writes(plans, indices, ops) }, nil
    end)
end

return M
