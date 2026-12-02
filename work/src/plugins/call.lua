-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local contract = require("contract")
local funcs = require("funcs")
local security = require("security")
local time = require("time")
local types = require("types")

local M = {}
local PLUGIN = "kickside.work:plugin"

function M.open(id: string, listed: boolean?): (types.PluginClient?, error?)
    local definition, err = contract.get(PLUGIN)
    if err then return nil, err end
    local client, refusal = definition:open(id)
    if refusal and refusal:kind() == errors.PERMISSION_DENIED then
        if listed == nil then
            local implementations, find_err = contract.find_implementations(PLUGIN)
            if find_err then return nil, find_err end
            for _, implementation in ipairs(implementations or {}) do
                if implementation == id then listed = true; break end
            end
        end
        if listed then
            return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "Work plugin is not admitted: " .. id,
                details = { code = "plugin_not_admitted", plugin = id } })
        end
    elseif refusal and refusal:kind() ~= errors.NOT_FOUND then return nil, refusal end
    if not client or not contract.is(client, PLUGIN) then
        return nil, errors.new({ kind = errors.INVALID, message = "Unknown Work plugin " .. id,
            details = { code = "unknown_plugin", plugin = id } })
    end
    return client :: types.PluginClient, nil
end

function M.actor(board: types.Board?): types.HookActor
    local current = security.actor()
    local groups: { string } = {}
    for id in pairs(board and board.caller and board.caller.groups or {}) do groups[#groups + 1] = id end
    table.sort(groups)
    return { id = current and current:id(), groups = groups }
end

function M.await(id: string, future: funcs.Future?, err: error?): (unknown, error?)
    if err or not future then return nil, err end
    local timer = time.timer("1s")
    local deadline = timer:channel()
    local selected = channel.select({ future:response():case_receive(), deadline:case_receive() })
    if selected.channel == deadline then
        future:cancel()
        return nil, errors.new({ kind = errors.TIMEOUT, message = "plugin hook exceeded its execution limit",
            details = { code = "plugin_hook_timeout", hook = id } })
    end
    timer:stop()
    local payload, failure = future:result()
    if failure or not payload then return nil, failure end
    return payload:data()
end

return M
