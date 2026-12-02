-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local call = require("call")
local catalog = require("catalog")
local clock = require("clock")
local contract = require("contract")
local local_types = require("local_types")
local operands = require("operands")
local predicates = require("predicates")
local plugin_rules = require("plugin_rules")
local time = require("time")
local types = require("types")
local M = {}
local CONTRACT = "kickside.work:operand"

function M.open(id: string): (local_types.OperandClient?, error?)
    local definition, err = contract.get(CONTRACT)
    if err or not definition then return nil, err end
    local client, refusal = definition:open(id)
    return (client :: unknown) :: local_types.OperandClient?, refusal
end

function M.owner(active: { types.PluginDecl }?, id: string): (string?, error?)
    local namespace = id:match("^([^:]+):")
    for _, activation in ipairs(active or {}) do
        if activation.use:match("^([^:]+):") == namespace then
            local plugin, err = catalog.load(activation.use)
            if err then return nil, err end
            for _, binding in ipairs(plugin and plugin.operands or {}) do
                if binding == id then return activation.use, nil end
            end
        end
    end
    return nil, errors.new({ kind = errors.INVALID, message = "operand requires its declared plugin",
        details = { code = "plugin_seam_unowned" } })
end

function M.prepare(where: unknown, board_id: string, actor: string?, active: { types.PluginDecl }?,
    resolve: types.Resolver?): (types.OperandEnv?, error?)
    local refs, err = operands.collect(where)
    if err or not refs then return nil, err end
    if resolve and next(refs) then
        local used: { [string]: boolean } = {}
        local _, inspect_err = predicates.inspect(where, used, 1)
        if inspect_err then return nil, inspect_err end
        for field in pairs(used) do
            local _, access_err = resolve(field)
            if access_err and access_err:kind() == errors.PERMISSION_DENIED then return nil, access_err end
        end
    end
    local now = time.now()
    local resolved: { [string]: types.OperandResult } = {}
    local caller = next(refs) and call.actor() or nil
    for key, ref in pairs(refs) do
        local _, owner_err = M.owner(active, ref.id)
        if owner_err then return nil, owner_err end
        local client, open_err = M.open(ref.id)
        if open_err or not client then return nil, open_err end
        local future, start_err = client:evaluate_async({ board_id = board_id, config = ref.config or table.create(0, 1),
            actor = caller :: types.HookActor, ref = ref })
        local result, evaluation_err = call.await(ref.id, future, start_err)
        if evaluation_err then return nil, errors.wrap(evaluation_err, "operand unavailable") end
        local result_err = plugin_rules.operand_result(result)
        if result_err then return nil, result_err end
        resolved[key] = result :: types.OperandResult
    end
    return { actor = actor, now = function(seconds: integer): string return clock.offset(seconds, now) end, operands = resolved }, nil
end

return M
