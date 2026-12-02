-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local call = require("call")
local catalog = require("catalog")
local contract = require("contract")
local failure = require("failure")
local fields = require("fields")
local local_types = require("local_types")
local rules = require("rules")
local types = require("types")
local plugin_rules = require("plugin_rules")
local M = {}
local GUARD = "kickside.work:guard"

local function unavailable(id: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "guard " .. id .. " unavailable",
        details = { code = "guard_unavailable", guard = id } })
end

function M.open(id: string): (local_types.GuardClient?, error?)
    local definition, err = contract.get(GUARD)
    if err then return nil, err end
    local client, refusal = definition:open(id)
    if refusal and refusal:kind() ~= errors.NOT_FOUND and refusal:kind() ~= errors.PERMISSION_DENIED then return nil, refusal end
    if not client or not contract.is(client, GUARD) then return nil, unavailable(id) end
    return (client :: unknown) :: local_types.GuardClient, nil
end

local function declared(active: { types.PluginDecl }?, cache: local_types.GuardDeclarations, id: string): (types.AuthoringChoice?, error?)
    local namespace = id:match("^([^:]+):")
    if not namespace then return nil, nil end
    local by_id = cache[namespace]
    if not by_id then
        by_id = {}
        for _, activation in ipairs(active or {}) do
            if activation.use:match("^([^:]+):") == namespace then
                local plugin, err = catalog.load(activation.use)
                if err then
                    local kind, code = err:kind(), (err:details() or {}).code
                    if kind ~= errors.NOT_FOUND and kind ~= errors.PERMISSION_DENIED and code ~= "unknown_plugin"
                        and code ~= "plugin_not_admitted" then return nil, err end
                end
                if plugin then
                    for _, guard in ipairs(plugin.guards) do by_id[guard.id] = guard end
                end
            end
        end
        cache[namespace] = by_id
    end
    return by_id[id], nil
end

function M.validate(compiled: types.Compiled): error?
    local cache: local_types.GuardDeclarations = {}
    return plugin_rules.validate_guards(compiled, function(id: string): (types.AuthoringChoice?, error?)
        local guard, load_err = declared(compiled.plugins, cache, id)
        if load_err then return nil, load_err end
        if not guard then return nil, failure.invalid("guard " .. id .. " requires its declared plugin", { code = "plugin_seam_unowned" }) end
        local _, err = M.open(id)
        return guard, err
    end)
end

function M.evaluate(board: types.Board, item: types.Item, transition: types.Transition?, ids: { string }?): (boolean, { types.Finding }?, error?)
    if not ids or #ids == 0 then return true, {}, nil end
    if board.caller_error then return false, nil, board.caller_error end
    -- Reuse descriptions across this snapshot and open each binding in the caller's frame.
    local cache: local_types.GuardDeclarations = board.guard_declarations or {}
    board.guard_declarations = cache
    for _, id in ipairs(ids) do
        local guard, load_err = declared(board.compiled.plugins, cache, id)
        if load_err then return false, nil, load_err end
        if not guard then return false, nil, unavailable(id) end
        local client, err = M.open(id)
        if err or not client then return false, nil, err end
        local held: types.JsonObject = table.create(0, 1)
        for _, code in ipairs(guard.reads) do
            local field = board.model.fields[code]
            if not field then return false, nil, failure.invalid("guard reads unknown field " .. code, { code = "guard_field_unknown" }) end
            if not rules.field(board, field, "read", item.document) then return false, nil, rules.denied(code) end
            local value = fields.value(field, item)
            if value ~= nil then
                local surface, serr = fields.surface(field, value)
                if serr then return false, nil, serr end
                held[field.code] = surface
            end
        end
        local request: types.GuardRequest = { config = table.create(0, 1), item = { id = item.item_id, type = item.type, state = item.state,
            category = item.category, parent = item.parent_id, rank = item.rank, values = held }, transition = transition, actor = call.actor(board) }
        local future, start_err = client:evaluate_async(request)
        local answer, aerr = call.await(id, future, start_err)
        if aerr then return false, nil, errors.wrap(aerr, "guard " .. id .. " unavailable") end
        local result, rerr = plugin_rules.guard_result(answer)
        if rerr or not result then return false, nil, rerr end
        if not result.allow then return false, result.findings, nil end
    end
    return true, {}, nil
end

return M
