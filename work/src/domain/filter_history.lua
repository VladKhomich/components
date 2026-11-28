-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Validate history predicates and normalize comparison values.
local values = require("values")
local operands = require("operands")
local types = require("types")

local M = {}

local KEYS: { [string]: boolean } = { field = true, ctx = true, was = true, changed = true, from = true, to = true, by = true, during = true }

local function invalid(message: string): error
    return errors.new({ details = { code = "invalid_filter" }, kind = errors.INVALID, message = message })
end

-- comparable reports whether a value's stored JSON identifies it: a field whose
-- equality folds case or converts units stores values that differ and compare equal.
local function comparable(target: types.ColumnTarget): boolean
    if target.set then return false end
    if target.shape.form == "quantity" then return false end
    return target.shape.config.case ~= "insensitive"
end

-- moment preserves an inclusive bound in the stored instant representation.
local function moment(reader: types.Reader, raw: unknown, hooks: types.PredicateHooks?): (string?, error?)
    local v, err = operands.resolve(reader, raw, hooks)
    if err then return nil, err end
    local normal, nerr = values.normalize({ form = "time", cardinality = "one", config = {} }, v)
    if nerr or type(normal) ~= "string" then return nil, invalid("during takes timestamps") end
    local stem = (normal :: string):match("^(.-T%d%d:%d%d:%d%d)%.?%d*Z$")
    if not stem then return nil, invalid("during takes timestamps, not dates") end
    return values.key("time", normal, {})
end

function M.compile(reader: types.Reader, resolve: types.Resolver, raw: unknown, hooks: types.PredicateHooks?): (types.HistoryPredicate?, error?)
    if type(raw) ~= "table" then return nil, invalid("history takes an object") end
    local h = raw :: { [string]: unknown }
    for k in pairs(h) do
        if not KEYS[k] then return nil, invalid("history has unknown key " .. tostring(k)) end
    end
    if type(h.field) ~= "string" then return nil, invalid("history needs a field") end
    if h.ctx ~= nil and type(h.ctx) ~= "table" then return nil, invalid("history takes ctx as an object") end
    local target, terr = resolve(h.field :: string, h.ctx :: { [string]: string }?)
    if terr or not target then return nil, terr or invalid("unknown field " .. tostring(h.field)) end
    local field_id = target.field_id
    if field_id == nil then return nil, invalid(tostring(h.field) .. " keeps no history") end

    local by: string? = nil
    if h.by ~= nil then
        if type(h.by) == "table" and (h.by :: { [string]: unknown })["$actor"] == nil then return nil, invalid("by takes an actor id") end
        local v, err = operands.resolve(reader, h.by, hooks)
        if err then return nil, err end
        if type(v) ~= "string" or v == "" then return nil, invalid("by takes an actor id") end
        by = v :: string
    end
    local from: string?, to: string? = nil, nil
    if h.during ~= nil then
        local d = h.during
        if type(d) ~= "table" or #(d :: { unknown }) ~= 2 then return nil, invalid("during takes [from, to]") end
        local list = d :: { unknown }
        local a, aerr = moment(reader, list[1], hooks)
        if aerr or not a then return nil, aerr or invalid("during takes timestamps") end
        local b, berr = moment(reader, list[2], hooks)
        if berr or not b then return nil, berr or invalid("during takes timestamps") end
        if a > b then return nil, invalid("during takes [from, to] in order") end
        from, to = a, b
    end
    if h.changed ~= nil and h.changed ~= true then return nil, invalid("changed takes true") end
    if (h.from ~= nil or h.to ~= nil) and h.changed ~= true then return nil, invalid("from and to require changed") end
    if h.was ~= nil and h.changed ~= nil then return nil, invalid("was and changed are separate history predicates") end
    local function encoded(raw: unknown): (string?, error?)
        if raw == nil then return nil, nil end
        if not comparable(target :: types.ColumnTarget) then return nil, invalid(tostring(h.field) .. " cannot compare history values") end
        local value, err = operands.resolve(reader, raw, hooks)
        if err then return nil, err end
        local input = value
        if target.coerce then
            local coerced, cerr = target.coerce(value)
            if cerr then return nil, cerr end
            input = coerced
        end
        local normal, nerr = values.normalize({ form = target.shape.form, cardinality = "one", config = target.shape.config }, input)
        if nerr or normal == nil then return nil, nerr or invalid("history requires a value") end
        return values.canonical(normal), nil
    end
    local held, herr = encoded(h.was)
    if herr then return nil, herr end
    local before, berr = encoded(h.from)
    if berr then return nil, berr end
    local after, aerr = encoded(h.to)
    if aerr then return nil, aerr end
    return { kind = "history", field_id = field_id, intervals = target.intervals, by = by, from = from, to = to,
        held = held, before = before, after = after }, nil
end

return M
