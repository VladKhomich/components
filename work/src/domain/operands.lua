-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Operands: request values resolved when a query compiles. { "$actor": "id" }
-- is the reader's actor and { "$now": "<ISO 8601 duration>" } the canonical
-- time at that offset from now, in weeks, days, hours, minutes and seconds.
-- Months and years vary in length, so they are refused.
local values = require("values")
local durations = require("durations")
local types = require("types")

local M = {}

-- MAX_OFFSET_SECONDS bounds a $now offset to the range of canonical timestamps.
local MAX_OFFSET_SECONDS = 86400 * 366 * 1000

local function invalid(message: string): error
    return errors.new({ details = { code = "invalid_operand" }, kind = errors.INVALID, message = message })
end

-- operand_name names the operand raw states, if it states one.
local function operand_name(raw: { [string]: unknown }): string?
    local name = next(raw)
    if type(name) == "string" and name:sub(1, 1) == "$" then return name end
    return nil
end

-- resolve returns raw, or the value of the operand raw states.
function M.resolve(env: types.OperandEnv, raw: unknown): (unknown, error?)
    if type(raw) ~= "table" then return raw, nil end
    local t = raw :: { [string]: unknown }
    local name = operand_name(t)
    if not name then return raw, nil end
    if next(t, name) ~= nil then return nil, invalid("an operand holds one key") end
    if name == "$operand" then
        local resolved = env.operands and env.operands[values.canonical(t[name])]
        if resolved == nil then
            return nil, errors.new({ kind = errors.INVALID, details = { code = "operand_unresolved" }, message = "plugin operand was not resolved" })
        end
        return resolved, nil
    end
    if name == "$actor" then
        if t[name] ~= "id" then return nil, invalid("$actor takes id") end
        if not env.actor then return nil, invalid("$actor needs an identified reader") end
        return env.actor, nil
    elseif name == "$now" then
        local text = t[name]
        local parsed = durations.duration(text, { signed = true, zero = true })
        local offset = parsed and math.tointeger(parsed)
        if not offset or math.abs(offset) > MAX_OFFSET_SECONDS then return nil, invalid("$now takes an ISO 8601 duration in weeks, days, hours, minutes and seconds") end
        if not env.now then return nil, invalid("$now needs a captured instant") end
        return env.now(offset), nil
    end
    return nil, invalid("unknown operand " .. name)
end

function M.collect(where: unknown): ({ [string]: types.OperandRef }?, error?)
    local refs: { [string]: types.OperandRef } = {}
    local count = 0
    local function take(raw: unknown): error?
        if type(raw) ~= "table" or raw["$operand"] == nil then return nil end
        local ref = raw["$operand"]
        if next(raw, "$operand") ~= nil or next(raw) ~= "$operand" or type(ref) ~= "table"
            or type(ref.id) ~= "string" or not ref.id:match("^[^:%s]+:[^:%s]+$")
            or (ref.config ~= nil and type(ref.config) ~= "table") then
            return invalid("$operand takes an exact binding id and optional config")
        end
        for key in pairs(ref) do
            if key ~= "id" and key ~= "config" then return invalid("unknown operand key") end
        end
        for key in pairs(ref.config or {}) do
            if type(key) ~= "string" then return invalid("operand config is an object") end
        end
        count = count + 1
        if count > 64 then return invalid("a predicate takes at most 64 operand references") end
        refs[values.canonical(ref)] = ref :: types.OperandRef
        return nil
    end
    local function list(raw: unknown): error?
        if type(raw) ~= "table" then return nil end
        for _, entry in ipairs(raw :: { unknown }) do
            local err = take(entry)
            if err then return err end
        end
        return nil
    end
    local function visit(raw: unknown, depth: integer): error?
        if depth > 16 then return invalid("operand nesting exceeds the traversal limit") end
        if type(raw) ~= "table" then return nil end
        local children = raw["and"] or raw["or"]
        if type(children) == "table" then
            for _, child in ipairs(children :: { unknown }) do
                local err = visit(child, depth + 1)
                if err then return err end
            end
        elseif raw["not"] ~= nil or raw.where ~= nil then
            return visit(raw["not"] or raw.where, depth + 1)
        elseif type(raw.history) == "table" then
            local history = raw.history
            return take(history.was) or take(history.from) or take(history.to) or list(history.during)
        elseif raw.op ~= "is_state" and raw.op ~= "is_null" and raw.op ~= "contains" and raw.op ~= "starts_with" then
            local err = take(raw.value)
            if err then return err end
            if raw.op == "in" or raw.op == "nin" or raw.op == "between" then return list(raw.value) end
        end
        return nil
    end
    local err = visit(where, 1)
    if err then return nil, err end
    return refs, nil
end

return M
