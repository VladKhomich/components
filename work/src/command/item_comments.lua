-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local plan_rules = require("plan_rules")
local consts = require("consts")
local domain = require("domain")
local store = require("store")
local types = require("types")
local uuid = require("uuid")

local M = require("prepare_context")
local EV = consts.EVENTS

local function mentions_of(raw: unknown): ({ domain.PrincipalDecl }?, domain.OpPlan?)
    if raw == nil then return {}, nil end
    if type(raw) ~= "table" or #raw > consts.LIMITS.mentions then
        return nil, plan_rules.invalid("invalid_mentions", "mentions is a bounded list of principals", "mentions")
    end
    local count = 0
    local out: { domain.PrincipalDecl } = {}
    for k, value in pairs(raw) do
        if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #raw or type(value) ~= "table" then
            return nil, plan_rules.invalid("invalid_mentions", "mentions is a list of principals", "mentions")
        end
        count = count + 1
        if type(value.kind) ~= "string" or not consts.PRINCIPAL_KINDS[value.kind] or type(value.id) ~= "string"
            or value.id == "" or #value.id > consts.LIMITS.mention_id_bytes then
            return nil, plan_rules.invalid("invalid_mentions", "mention requires a principal kind and id", "mentions")
        end
        for field in pairs(value) do
            if field ~= "kind" and field ~= "id" then return nil, plan_rules.invalid("invalid_mentions", "mention carries kind and id", "mentions") end
        end
        out[k] = { kind = value.kind, id = value.id }
    end
    if count ~= #raw then return nil, plan_rules.invalid("invalid_mentions", "mentions is a dense list", "mentions") end
    return out, nil
end

local function same_mentions(a: { domain.PrincipalDecl }, b: { domain.PrincipalDecl }): boolean
    if #a ~= #b then return false end
    for i, value in ipairs(a) do if value.kind ~= b[i].kind or value.id ~= b[i].id then return false end end
    return true
end

local function plan_comment(ctx: types.PrepareContext, op: domain.Op): domain.OpPlan
    local item, perr = M.locate(ctx, op.item)
    if perr or not item then return perr or plan_rules.invalid("item_required", "item required", "item") end
    if item.life ~= "live" then return plan_rules.result("invalid", plan_rules.FREE, "item_trashed", "item " .. item.item_id .. " is in the trash", "item") end
    local mentions, merr = mentions_of(op.mentions)
    if merr or not mentions then return merr or plan_rules.invalid("invalid_mentions", "invalid mentions", "mentions") end
    if op.comment == nil then
        if op.expect_comment_version ~= nil then
            return plan_rules.invalid("comment_required", "expect_comment_version requires a comment to edit or delete", "comment")
        end
        local count, count_err = store.count(ctx.db, "SELECT COUNT(*) AS n FROM kickside_work_comment WHERE board_id=$1 AND item_id=$2 AND deleted=0", { ctx.board.board_id, item.item_id })
        if count_err then return plan_rules.failed(count_err) end
        local slot = "comments:" .. item.item_id
        if (count :: integer) + (ctx.child_delta[slot] or 0) >= (ctx.board.compiled.policy.comments_per_item :: integer) then
            return plan_rules.invalid("comments_limit", "an item holds at most " .. ctx.board.compiled.policy.comments_per_item .. " live comments")
        end
        ctx.head_guard = ctx.board.applied_seq
        ctx.child_delta[slot] = (ctx.child_delta[slot] or 0) + 1
        if type(op.body) ~= "string" or op.body == "" or #op.body > consts.LIMITS.comment_bytes then
            return plan_rules.invalid("invalid_body", "comment body is 1 to " .. consts.LIMITS.comment_bytes .. " bytes", "body")
        end
        local id = uuid.v4()
        local plan: domain.OpPlan = { status = "applied", events = { plan_rules.event(EV.COMMENT_ADDED, "c:" .. id,
            { comment = id, item = item.item_id, body = op.body, mentions = mentions }) }, group = plan_rules.FREE, item = item.item_id, comment = id }
        return plan
    end
    local id = op.comment
    local group = "c:" .. id
    local comment = ctx.comments[id]
    if not comment then
        local found, err = store.comment(ctx.db, ctx.board.board_id, id)
        if err then return plan_rules.failed(err) end
        if not found or found.item_id ~= item.item_id then
            return plan_rules.result("invalid", group, "unknown_comment", "unknown comment " .. id, "comment")
        end
        comment = found
        ctx.comments[id] = comment
        ctx.comment_base[id] = comment.version
    end
    if comment.deleted then
        return plan_rules.result("invalid", group, "unknown_comment", "unknown comment " .. id, "comment")
    end
    if op.expect_comment_version ~= nil and op.expect_comment_version ~= comment.version then
        local conflict = plan_rules.result("conflict", group, "version_mismatch", "comment " .. id .. " is at version " .. comment.version,
            "expect_comment_version")
        conflict.item, conflict.comment = item.item_id, id
        return conflict
    end
    local plan: domain.OpPlan = { status = "applied", events = {}, group = group, item = item.item_id, comment = id }
    plan.expected = ctx.comment_base[id]
    if op.delete == true then
        local slot = "comments:" .. item.item_id
        ctx.child_delta[slot] = (ctx.child_delta[slot] or 0) - 1
        comment.version = comment.version + 1
        comment.deleted = true
        plan.events = { plan_rules.event(EV.COMMENT_DELETED, group, { comment = id, item = item.item_id }) }
        return plan
    end
    if type(op.body) ~= "string" or op.body == "" or #op.body > consts.LIMITS.comment_bytes then
        return plan_rules.result("invalid", group, "invalid_body", "comment body is 1 to " .. consts.LIMITS.comment_bytes .. " bytes", "body")
    end
    if op.body == comment.body and same_mentions(mentions, comment.mentions) then
        plan.status = "unchanged"
        return plan
    end
    comment.body = op.body
    comment.mentions = mentions
    comment.version = comment.version + 1
    plan.events = { plan_rules.event(EV.COMMENT_EDITED, group, { comment = id, item = item.item_id, body = op.body, mentions = mentions }) }
    return plan
end



return { plan_comment = plan_comment }
