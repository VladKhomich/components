-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry_values = require("registry_values")
local call = require("call")
local registry = require("registry")
local security = require("funcs")
local plugins = require("plugins")
local values = require("values")
local types = require("types")
local M = {}
local MAX_RESULT_BYTES = 65536

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

local function load(id: string, kind: string, active: { types.PluginDecl }?): (types.JsonObject?, error?)
    local err = plugins.seam(id, active)
    if err then return nil, err end
    local entry, rerr = registry.get(id)
    if rerr then return nil, rerr end
    if not entry or (entry.meta or {}).type ~= "kickside.work." .. kind then return nil, invalid("plugin_seam_invalid", id .. " is not a " .. kind) end
    return registry_values.canonical(entry.meta) :: types.JsonObject, nil
end

function M.operand(reader: types.Reader, raw: unknown): (types.OperandResult?, error?)
    if type(raw) ~= "table" or type(raw.id) ~= "string" then return nil, invalid("invalid_operand", "$operand names an id and optional config") end
    for key in pairs(raw) do if key ~= "id" and key ~= "config" then return nil, invalid("invalid_operand", "unknown operand key") end end
    if raw.config ~= nil and type(raw.config) ~= "table" then return nil, invalid("invalid_operand", "operand config is an object") end
    local meta, err = load(raw.id, "operand", reader.plugins)
    if err or not meta then return nil, err end
    local request: types.OperandRequest = { board_id = reader.board_id, config = raw.config or {}, actor = call.actor() }
    local future, start_err = funcs.async(raw.id, request)
    local answer, aerr = call.await(raw.id, future, start_err)
    if aerr then return nil, errors.wrap(aerr, "operand unavailable") end
    local remaining = 4096
    local active: { [table]: boolean } = {}
    local concrete: (unknown, integer) -> error?
    function concrete(value: unknown, depth: integer): error?
        remaining = remaining - 1
        if remaining < 0 or depth > 16 then return invalid("operand_result_invalid", "operand result exceeds its structural bound") end
        local kind = type(value)
        if kind == "number" then
            if value ~= value or value == math.huge or value == -math.huge then return invalid("operand_result_invalid", "operand numbers are finite") end
        elseif kind == "table" then
            local object = value :: table
            if active[object] then return invalid("operand_result_invalid", "operand results are acyclic") end
            active[object] = true
            local members, numeric = 0, false
            for key, member in pairs(value :: { [unknown]: unknown }) do
                members = members + 1
                if type(key) == "string" then
                    if key:sub(1, 1) == "$" then return invalid("operand_result_invalid", "operand returns concrete values") end
                elseif type(key) == "number" and math.tointeger(key) ~= nil and key >= 1 and key <= #object then numeric = true
                else return invalid("operand_result_invalid", "operand results are JSON values") end
                local err = concrete(member, depth + 1)
                if err then return err end
            end
            if members > 1000 or (numeric and members ~= #object) then return invalid("operand_result_invalid", "operand collections hold at most 1000 members") end
            active[object] = nil
        elseif kind ~= "string" and kind ~= "boolean" then return invalid("operand_result_invalid", "operand returns a concrete value") end
        return nil
    end
    local result_err = concrete(answer, 1)
    if result_err then return nil, result_err end
    if #values.canonical(answer) > MAX_RESULT_BYTES then return nil, invalid("operand_result_invalid", "operand result holds at most 64 KB") end
    return answer :: types.OperandResult, nil
end
return M
