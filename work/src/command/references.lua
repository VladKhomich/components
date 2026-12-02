-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local plan_rules = require("plan_rules")
local component = require("component")
local fields = require("fields")
local values = require("values")
local visibility_repo = require("visibility_repo")
local domain = require("domain")
local types = require("types")
local M = require("prepare_context")
local R = {}

local function allowed_state(states: { string }, state: string): boolean
    for _, allowed in ipairs(states) do if allowed == state then return true end end
    return false
end

function R.target(raw: unknown, board_id: string): (domain.Target?, domain.OpPlan?)
    if type(raw) ~= "table" then return nil, plan_rules.invalid("invalid_target", "relation target is { item, board? }", "target") end
    local ref = raw :: domain.TargetRef
    if type(ref.item) ~= "string" or ref.item == "" or (ref.board ~= nil and (type(ref.board) ~= "string" or ref.board == "")) then
        return nil, plan_rules.invalid("invalid_target", "relation target is { item, board? }", "target")
    end
    for key in pairs(raw) do
        if key ~= "item" and key ~= "board" then return nil, plan_rules.invalid("invalid_target", "relation target is { item, board? }", "target") end
    end
    return { item = ref.item, board = ref.board or board_id }, nil
end

local function access_changed(): domain.OpPlan
    return plan_rules.failed(errors.new({ kind = errors.UNAVAILABLE, message = "target board rules changed", details = { code = "access_projection_changed" } }))
end

-- All local and cross-board references use the command's admitted peer snapshots.
function R.resolve(ctx: types.PrepareContext, target: domain.Target): (domain.Item?, domain.OpPlan?)
    if target.board ~= ctx.board.board_id then
        local refused = ctx.peer_errors and ctx.peer_errors[target.board]
        if refused then return nil, plan_rules.failed(refused) end
        local allowed = ctx.access[target.board .. ":" .. (component.ACCESS.READ :: integer)]
        if allowed == nil then return nil, access_changed() end
        if not allowed then return nil, plan_rules.result("denied", plan_rules.FREE, "target_denied", "target board is unavailable", "target") end
    end
    local peer: domain.Item?, err: error?
    if target.board == ctx.board.board_id then peer, err = M.read(ctx, target.item)
    else peer, err = item_repo.get(ctx.db, target.board, target.item) end
    if err then return nil, plan_rules.failed(err) end
    local board = ctx.board
    if target.board ~= board.board_id then
        local loaded, lerr = board_repo.get(ctx.db, target.board)
        if lerr then return nil, plan_rules.failed(lerr) end
        if not loaded then return nil, plan_rules.invalid("invalid_reference", "target board is unavailable", "target") end
        local admitted = ctx.peer_boards and ctx.peer_boards[target.board]
        if not admitted or admitted.digest ~= loaded.digest then
            return nil, access_changed()
        end
        board = loaded
        board.caller = admitted.caller
    end
    board.dialect = ctx.dialect
    if peer then
        local allowed, aerr = visibility_repo.permits(ctx.db, board, peer.item_id)
        if aerr then return nil, plan_rules.failed(aerr) end
        if not allowed then peer = nil end
    end
    if not peer or peer.life ~= "live" then return nil, plan_rules.invalid("invalid_reference", "target item is unavailable", "target") end
    return peer, nil
end

function R.patch(ctx: types.PrepareContext, patch: { domain.PatchStep }): domain.OpPlan?
    for _, step in ipairs(patch) do
        local field = ctx.board.model.by_id[step.f]
        if field and field.type == "item" and step.v ~= nil then
            for _, value in ipairs(values.members(fields.shape(field), step.v)) do
                local board, item = (value :: domain.Ref).ref[2]:match("^([^/]+)/(.+)$")
                local peer, err = R.resolve(ctx, { board = board :: string, item = item :: string })
                if err then
                    if err.status == "unavailable" then return err end
                    return plan_rules.invalid("invalid_reference", "field reference is unavailable", field.code)
                end
                local target_type = field.config.item_type
                if target_type and (peer :: domain.Item).type ~= target_type then
                    return plan_rules.invalid("invalid_reference", "field reference must target item type " .. target_type, field.code)
                end
                local states = field.config.item_states
                if states and not allowed_state(states, (peer :: domain.Item).state) then
                    return plan_rules.invalid("invalid_reference", "field reference must target a permitted item state", field.code)
                end
            end
        end
    end
    return nil
end
return R
