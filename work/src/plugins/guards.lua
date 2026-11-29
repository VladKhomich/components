-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local call = require("call")
local catalog = require("catalog")
local contract = require("contract")
local failure = require("failure")
local fields = require("fields")
local funcs = require("funcs")
local rules = require("rules")
local types = require("types")
local values = require("values")
local M = {}
local GUARD = "kickside.work:guard"
local MAX_RESULT_BYTES = 65536

type GuardClient = { evaluate_async: (GuardClient, types.GuardRequest) -> (funcs.Future?, error?) }
type GuardDeclarations = { [string]: { [string]: types.AuthoringChoice } }

local function unavailable(id: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "guard " .. id .. " unavailable",
        details = { code = "guard_unavailable", guard = id } })
end

function M.open(id: string): (GuardClient?, error?)
    local definition, err = contract.get(GUARD)
    if err then return nil, err end
    local client, refusal = definition:open(id)
    if refusal and refusal:kind() ~= errors.NOT_FOUND and refusal:kind() ~= errors.PERMISSION_DENIED then return nil, refusal end
    if not client or not contract.is(client, GUARD) then return nil, unavailable(id) end
    return (client :: unknown) :: GuardClient, nil
end

local function declared(active: { types.PluginDecl }?, cache: GuardDeclarations, id: string): types.AuthoringChoice?
    local namespace = id:match("^([^:]+):")
    if not namespace then return nil end
    local by_id = cache[namespace]
    if not by_id then
        by_id = {}
        for _, activation in ipairs(active or {}) do
            if activation.use:match("^([^:]+):") == namespace then
                local plugin = catalog.load(activation.use)
                if plugin then
                    for _, guard in ipairs(plugin.guards) do by_id[guard.id] = guard end
                end
            end
        end
        cache[namespace] = by_id
    end
    return by_id[id]
end

function M.validate(compiled: types.Compiled): error?
    local cache: GuardDeclarations = {}
    for _, process in ipairs(compiled.processes) do
        local function check(ids: { string }?): error?
            for _, id in ipairs(ids or {}) do
                local guard = declared(compiled.plugins, cache, id)
                if not guard then return failure.invalid("guard " .. id .. " requires its declared plugin", { code = "plugin_seam_unowned" }) end
                local _, err = M.open(id)
                if err then return err end
                for _, code in ipairs(guard.reads) do
                    local found = false
                    for _, f in ipairs(compiled.fields) do if f.code == code then found = true end end
                    if not found then return failure.invalid("guard reads unknown field " .. code, { code = "guard_field_unknown" }) end
                end
            end
            return nil
        end
        for _, state in ipairs(process.states) do
            local err = check(state.invariants)
            if err then return err end
        end
        for _, transition in ipairs(process.transitions) do
            local err = check(transition.guards)
            if err then return err end
        end
    end
    return nil
end

local function invalid_guard(message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = message, details = { code = "guard_result_invalid" } })
end

local function guard_result(answer: unknown): (types.GuardResult?, error?)
    if type(answer) ~= "table" or type(answer.allow) ~= "boolean" or type(answer.findings) ~= "table" or #answer.findings > 64 then
        return nil, invalid_guard("guard returns allow and bounded findings")
    end
    local bytes = 0
    for key, finding in pairs(answer.findings) do
        if type(key) ~= "number" or math.tointeger(key) == nil or key < 1 or key > #answer.findings then
            return nil, invalid_guard("guard findings are a list")
        end
        if type(finding) ~= "table" or type(finding.code) ~= "string" or type(finding.message) ~= "string"
            or (finding.field ~= nil and type(finding.field) ~= "string") then
            return nil, invalid_guard("guard finding requires code and message and may name a field")
        end
        for name in pairs(finding) do
            if name ~= "code" and name ~= "message" and name ~= "field" then
                return nil, invalid_guard("guard finding contains an unknown property")
            end
        end
        bytes = bytes + #finding.code + #finding.message + #(finding.field or "")
        if bytes > MAX_RESULT_BYTES then return nil, invalid_guard("guard findings hold at most 64 KB") end
    end
    if #values.canonical(answer.findings) > MAX_RESULT_BYTES then
        return nil, invalid_guard("guard findings hold at most 64 KB")
    end
    return answer :: types.GuardResult, nil
end

function M.evaluate(board: types.Board, item: types.Item, transition: types.Transition?, ids: { string }?): (boolean, { types.Finding }?, error?)
    if not ids or #ids == 0 then return true, {}, nil end
    if board.caller_error then return false, nil, board.caller_error end
    -- Reuse descriptions across this snapshot and open each binding in the caller's frame.
    local cache: GuardDeclarations = board.guard_declarations or {}
    board.guard_declarations = cache
    for _, id in ipairs(ids) do
        local guard = declared(board.compiled.plugins, cache, id)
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
        local result, rerr = guard_result(answer)
        if rerr or not result then return false, nil, rerr end
        if not result.allow then return false, result.findings, nil end
    end
    return true, {}, nil
end

return M
