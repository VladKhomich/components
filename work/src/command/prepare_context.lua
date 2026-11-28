-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local plan_rules = require("plan_rules")
local storage_types = require("storage_types")
local component = require("component")
local conditions = require("conditions")
local consts = require("consts")
local domain = require("domain")
local link_repo = require("link_repo")
local types = require("types")
local flow = require("flow")
local identity = require("identity")
local seams = require("seams")

local rules = require("rules")
local visibility_repo = require("visibility_repo")
local failure = require("failure")
local M = {}

-- Shared parts of prepare: the run context, plan results, item reads and access checks every op family uses.

-- types.PrepareContext is the state of one prepare run: the items and comments it read (mutated
-- as ops are planned), the versions they had when first read, and the relations
-- planned so far.

-- read returns the item as the command sees it: through the cache, with its
-- starting version remembered for the write's expectation.
function M.read(ctx: types.PrepareContext, item_id: string): (domain.Item?, error?)
    local item = ctx.items[item_id]
    if not item then
        local allowed, aerr = visibility_repo.permits(ctx.db, ctx.board, item_id)
        if aerr or not allowed then return nil, aerr end
        local loaded, err = item_repo.get(ctx.db, ctx.board.board_id, item_id)
        if err or not loaded then return nil, err end
        item = loaded
        for _, move in ipairs(ctx.moves) do
            if item.path:sub(1, #move.previous) == move.previous then item.path = move.path .. item.path:sub(#move.previous + 1) end
        end
        ctx.items[item_id] = item
        ctx.base[item_id] = item.version
    end
    local err = plan_rules.reservation(item)
    if err then return nil, err end
    return rules.visible(ctx.board, item.document) and item or nil, nil
end

function M.locate(ctx: types.PrepareContext, ref: string?): (domain.Item?, domain.OpPlan?)
    if type(ref) ~= "string" or ref == "" then return nil, plan_rules.invalid("item_required", "item required", "item") end
    local item, err = M.read(ctx, ref)
    if err then return nil, plan_rules.failed(err) end
    if not item or item.life == "purged" then return nil, plan_rules.result("invalid", plan_rules.FREE, "unknown_item", "unknown item " .. ref, "item") end
    return item, nil
end

function M.allows(ctx: types.PrepareContext, board_id: string, mask: integer): (boolean, error?)
    local key = board_id .. ":" .. mask
    local known = ctx.access[key]
    if known ~= nil then return known end
    local _, err = component.validate_access(board_id, mask)
    local allowed, aerr = failure.authorization(err :: error?)
    if aerr then return false, aerr end
    ctx.access[key] = allowed
    return allowed, nil
end

-- done answers an op on an existing item: its version after the op, and the
-- version the write must expect, which is the one the command first read.
function M.done(ctx: types.PrepareContext, item: domain.Item, group: string, events: { domain.Event }): domain.OpPlan
    return { status = #events > 0 and "applied" or "unchanged", events = events, group = group, item = item.item_id,
        version = item.version, expected = ctx.base[item.item_id] }
end

-- child_limit checks projected children plus reservations from earlier ops.
function M.child_limit(ctx: types.PrepareContext, parent: domain.Item): domain.OpPlan?
    local t = ctx.board.model.item_types[parent.type]
    local carries = false
    for _, key in ipairs(t and t.fields or {}) do
        if ctx.board.model.fields[key].rollup then carries = true end
    end
    if not carries then return nil end
    ctx.head_guard = ctx.board.applied_seq
    local count, err = item_repo.child_count(ctx.db, ctx.board.board_id, parent.item_id)
    if err then return plan_rules.failed(err) end
    if (count or 0) + (ctx.child_delta[parent.item_id] or 0) >= consts.LIMITS.rollup_children then
        return plan_rules.invalid("children_limit", "parent holds at most " .. consts.LIMITS.rollup_children .. " children", "parent")
    end
    return nil
end

-- link_limit bounds the links a holder of a rollup over the relation can gain.
function M.link_limit(ctx: types.PrepareContext, relation: domain.Relation, holder: string): domain.OpPlan?
    local carried = false
    for _, f in ipairs(ctx.board.compiled.fields) do
        if f.rollup and f.rollup.of == relation.id then carried = true end
    end
    if not carried then return nil end
    ctx.head_guard = ctx.board.applied_seq
    local count, err = link_repo.incident(ctx.db, ctx.board.board_id, relation.id, holder)
    if err then return plan_rules.failed(err) end
    local slot = "link:" .. relation.id .. ":" .. holder
    if (count or 0) + (ctx.child_delta[slot] or 0) >= consts.LIMITS.rollup_links then
        return plan_rules.invalid("links_limit", "an item holds at most " .. consts.LIMITS.rollup_links .. " links of " .. relation.id, "target")
    end
    ctx.child_delta[slot] = (ctx.child_delta[slot] or 0) + 1
    return nil
end

function M.reserve_child(ctx: types.PrepareContext, id: string?, delta: integer)
    if id then ctx.child_delta[id] = (ctx.child_delta[id] or 0) + delta end
end

-- context starts a prepare run for the actor and the command time.
function M.context(db: storage_types.Executor, board: domain.Board, actor: string, now: string, dialect: string): types.PrepareContext
    local principal, principal_err = identity.principal_of_key(actor)
    return { principal = principal :: domain.PrincipalDecl?, principal_error = principal_err :: error?,
        auto = { steps = 0, chain = {} }, db = db, dialect = dialect, board = board, items = {}, base = {}, child_delta = {},
        comments = {}, comment_base = {}, links = {}, moves = {}, access = {}, actor = actor, now = now }
end


function M.run(ctx: types.PrepareContext, recorded: domain.Model): domain.Run
    local function check(item: domain.Item, where: unknown): (boolean, error?)
        return conditions.check(ctx.db, ctx.board, recorded, item, where, ctx.actor, ctx.dialect,
            { items = ctx.items, links = ctx.links }, function() ctx.head_guard = ctx.board.applied_seq end)
    end
    return { actor = ctx.actor, at = ctx.now, principal = ctx.principal, principal_error = ctx.principal_error,
        check = check, guard = seams.guard, budget = ctx.auto }
end

local function copy<T>(value: T): T
    local out: { [unknown]: unknown } = {}
    for key, member in pairs(value :: { [unknown]: unknown }) do out[key] = member end
    return out :: T
end

function M.fork(ctx: types.PrepareContext): types.PrepareContext
    local out = copy(ctx)
    out.auto = { steps = ctx.auto.steps, chain = copy(ctx.auto.chain) }
    out.items = {}
    for id, item in pairs(ctx.items) do out.items[id] = flow.copy(item) end
    out.comments = {}
    for id, comment in pairs(ctx.comments) do out.comments[id] = copy(comment) end
    out.base, out.links = copy(ctx.base), copy(ctx.links)
    out.comment_base, out.child_delta, out.moves = copy(ctx.comment_base), copy(ctx.child_delta), copy(ctx.moves)
    return out
end

function M.adopt(ctx: types.PrepareContext, work: types.PrepareContext)
    ctx.auto = work.auto
    ctx.items, ctx.comments, ctx.base = work.items, work.comments, work.base
    ctx.links, ctx.comment_base, ctx.child_delta, ctx.moves = work.links, work.comment_base, work.child_delta, work.moves
end

return M
