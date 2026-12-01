-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Caller authority resolves the live directory memberships for each operation.
local funcs = require("funcs")
local contract = require("contract")
local component = require("component")
local rules = require("rules")
local domain = require("domain")
local types = require("types")
local approvals = require("approvals")
local M = {}

function M.unavailable(message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = false, message = message, details = { code = "contract_unavailable" } })
end

type Directory = {
    exists: (self: Directory, input: { type: string, id: string }) -> (unknown, error?),
    groups: (self: Directory, input: { id: string }) -> (unknown, error?),
}

local function open_directory(): (Directory?, error?)
    local definition, err = contract.get("kickside.contract:directory")
    if err then return nil, errors.wrap(err, "principal directory cannot resolve") end
    if not definition then return nil, M.unavailable("principal directory is unavailable") end
    local directory, oerr = definition:open()
    if oerr then return nil, errors.wrap(oerr, "principal directory cannot open") end
    if not directory then return nil, M.unavailable("principal directory cannot open") end
    return directory :: Directory, nil
end

function M.group_exists(id: string): (boolean, error?)
    local directory, err = open_directory()
    if not directory then return false, err end
    local answer, eerr = directory:exists({ type = "group", id = id })
    if eerr then return false, errors.wrap(eerr :: error, "holder group cannot resolve") end
    if type(answer) ~= "table" or type((answer :: { exists: unknown }).exists) ~= "boolean" then
        return false, M.unavailable("holder group answer is malformed")
    end
    return (answer :: { exists: boolean }).exists, nil
end

function M.groups_of(id: string): ({ string }?, boolean, error?)
    local directory, err = open_directory()
    if not directory then return nil, false, err end
    local answer, gerr = directory:groups({ id = id })
    if gerr then return nil, false, errors.wrap(gerr :: error, "live groups cannot resolve") end
    if type(answer) ~= "table" then return nil, false, M.unavailable("live groups cannot resolve") end
    local result = answer :: { active: boolean?, groups: { unknown }? }
    if type(result.groups) ~= "table" then return nil, false, M.unavailable("live groups are malformed") end
    if #result.groups > rules.MAX_GROUPS then return nil, false, M.unavailable("live groups exceed the cap of 100") end
    local groups: { string } = {}
    for _, group in ipairs(result.groups) do
        if type(group) ~= "string" or group == "" then return nil, false, M.unavailable("live group is malformed") end
        groups[#groups + 1] = group
    end
    return groups, result.active == true, nil
end

function M.for_board(board_id: string, compiled: domain.Compiled, context: types.ReadContext?, approval_groups: { string }?): (domain.AccessCaller?, error?)
    local groups: { string } = {}
    local seen: { [string]: boolean } = {}
    local function collect(holders: { domain.Holder }?)
        for _, holder in ipairs(holders or {}) do
            if holder.group and not seen[holder.group] then groups[#groups + 1] = holder.group; seen[holder.group] = true end
        end
    end
    for _, id in ipairs(approval_groups or {}) do
        if not seen[id] then groups[#groups + 1] = id; seen[id] = true end
    end
    for _, process in ipairs(compiled.processes) do
        for _, state in ipairs(process.states) do
            local rule = approvals.rule(state)
            for _, id in ipairs(rule and approvals.groups(rule) or {}) do
                if not seen[id] then groups[#groups + 1] = id; seen[id] = true end
            end
        end
    end
    for _, level in ipairs(compiled.visibility and compiled.visibility.levels or {}) do collect(level.holders) end
    for _, field in ipairs(compiled.fields) do
        if field.access then collect(field.access.read); collect(field.access.write) end
    end
    local caller = context and context.caller
    if caller then
        local unchecked: { string } = {}
        for _, id in ipairs(groups) do
            if not context.holders[id] then unchecked[#unchecked + 1] = id end
        end
        if #unchecked > 0 then
            local checked, err = funcs.call("kickside.work.read:resolve_principal", { groups = unchecked, validate_only = true })
            if err then return nil, err end
            if checked ~= true then return nil, M.unavailable("holder groups cannot resolve") end
            for _, id in ipairs(unchecked) do context.holders[id] = true end
        end
    else
        local result, err = funcs.call("kickside.work.read:resolve_principal", { groups = groups })
        if err then return nil, err end
        if type(result) ~= "table" then return nil, M.unavailable("caller authority is unavailable") end
        caller = result :: domain.AccessCaller
        if context then
            context.caller = caller
            for _, id in ipairs(groups) do context.holders[id] = true end
        end
    end
    caller = { principal = caller.principal, groups = caller.groups, admin = false }
    local _, aerr = component.validate_access(board_id, component.ACCESS.ADMIN :: integer)
    if aerr and aerr:kind() ~= errors.PERMISSION_DENIED then return nil, errors.wrap(aerr :: error, "board ADMIN cannot resolve") end
    if not aerr then
        local groups: { string } = {}
        for id in pairs(caller.groups) do groups[#groups + 1] = id end
        local allowed, lerr = component.validate_principal_access(board_id, component.ACCESS.ADMIN :: integer, caller.principal, groups, nil)
        if lerr then return nil, errors.wrap(lerr :: error, "live board ADMIN cannot resolve") end
        caller.admin = allowed
    end
    return caller, nil
end

function M.resolve(board: domain.Board, context: types.ReadContext?, approval_groups: { string }?): error?
    local needed = board.compiled.visibility ~= nil or #(approval_groups or {}) > 0
    for _, field in ipairs(board.compiled.fields) do needed = needed or field.access ~= nil end
    for _, process in ipairs(board.compiled.processes) do
        needed = needed or process.migration == "pin"
        for _, state in ipairs(process.states) do
            local rule = approvals.rule(state)
            needed = needed or #(state.invariants or {}) > 0 or rule ~= nil
        end
        for _, transition in ipairs(process.transitions) do needed = needed or #(transition.guards or {}) > 0 end
    end
    if not needed then return nil end
    local caller, err = M.for_board(board.board_id, board.compiled, context, approval_groups)
    if err then return err end
    board.caller = caller
    return nil
end
return M
