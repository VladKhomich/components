-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Validate query predicates and normalize their operands.
local values = require("values")
local operands = require("operands")
local filter_history = require("filter_history")
local filter_relation = require("filter_relation")
local types = require("types")

local M = {}

-- LIMITS bound one tree: nesting, leaves, and values across all leaves.
M.LIMITS = { depth = 6, leaves = 64, values = 500 }

local RANGE: { [string]: boolean } = { lt = true, lte = true, gt = true, gte = true }
local LEAF_KEYS: { [string]: boolean } = { field = true, ctx = true, op = true, value = true }

local function invalid(message: string): error
    return errors.new({ details = { code = "invalid_filter" }, kind = errors.INVALID, message = message })
end

-- stored turns a request value into the column's stored form: the order value
-- for number columns, the key for the others.
local function stored(target: types.ColumnTarget, raw: unknown): (types.ColumnValue?, error?)
    local input = raw
    if target.coerce then
        local coerced, cerr = target.coerce(raw)
        if cerr then return nil, cerr end
        input = coerced
    end
    local value, err = values.normalize({ form = target.shape.form, cardinality = "one", config = target.shape.config }, input)
    if err or value == nil then return nil, err end
    if target.kind == "number" then return values.order(target.shape.form, value :: types.Scalar, target.shape.config) end
    return values.key(target.shape.form, value :: types.Scalar, target.shape.config)
end

local function one(c: types.FilterCompilation, target: types.ColumnTarget, label: string, raw: unknown): (types.ColumnValue?, error?)
    local resolved, oerr = operands.resolve(c.operands, raw)
    if oerr then return nil, oerr end
    if resolved == nil then return nil, invalid(label .. " needs a value") end
    if c.values < 1 then return nil, invalid("a filter tree holds at most " .. M.LIMITS.values .. " values") end
    c.values = c.values - 1
    local v, err = stored(target, resolved)
    if err then return nil, err end
    if v == nil then return nil, invalid(label .. " needs a value") end
    return v, nil
end

local function many(c: types.FilterCompilation, target: types.ColumnTarget, label: string, raw: unknown): ({ types.ColumnValue }?, error?)
    local resolved, err = operands.resolve(c.operands, raw)
    if err then return nil, err end
    if type(resolved) ~= "table" or #(resolved :: { unknown }) == 0 then return nil, invalid(label .. " needs a list of values") end
    if target.column == "item_id" and #(resolved :: { unknown }) > 200 then return nil, invalid(label .. " takes at most 200 ids") end
    local out: { types.ColumnValue } = {}
    for i, item in ipairs(resolved :: { unknown }) do
        local v, err = one(c, target, label, item)
        if err or v == nil then return nil, err end
        out[i] = v
    end
    return out, nil
end

-- text_operand checks a contains or starts_with operand: a non-empty string in
-- the field's own key form, so a case-insensitive field matches as it stores.
local function text_operand(c: types.FilterCompilation, target: types.ColumnTarget, label: string, raw: unknown): (types.ColumnValue?, error?)
    if target.set or target.kind ~= "key" or target.shape.form ~= "text" then return nil, invalid(label .. " applies to single text fields") end
    if type(raw) ~= "string" or raw == "" then return nil, invalid(label .. " needs non-empty text") end
    return one(c, target, label, raw)
end

-- The exclusive upper bound is the next Unicode scalar prefix in binary order.
local function prefix_end(prefix: string): string?
    local last = #prefix + 1
    while last > 1 do
        last = utf8.offset(prefix, -1, last) :: integer
        local scalar = utf8.codepoint(prefix, last)
        if scalar < 0x10FFFF then
            return prefix:sub(1, last - 1) .. utf8.char(scalar == 0xD7FF and 0xE000 or scalar + 1)
        end
    end
    return nil
end

local function member_of(c: types.FilterCompilation, target: types.ColumnTarget, label: string, raw: unknown): (types.Predicate?, error?)
    if not target.principal then return nil, invalid(label .. " applies to principal fields") end
    local resolved, err = operands.resolve(c.operands, raw)
    if err then return nil, err end
    local groups = type(resolved) == "string" and { resolved } or resolved
    if type(groups) ~= "table" or #(groups :: { unknown }) == 0 then return nil, invalid(label .. " takes a group id or a nonempty list") end
    local wanted: { [string]: boolean } = {}
    local count = 0
    for key, group in pairs(groups :: { [unknown]: unknown }) do
        if type(key) ~= "number" or math.tointeger(key) == nil or key < 1 or key > #(groups :: { unknown }) or type(group) ~= "string" or group == "" then
            return nil, invalid(label .. " takes a dense list of group ids")
        end
        wanted[group] = true
        count = count + 1
    end
    if count > c.values then return nil, invalid("a filter tree holds at most " .. M.LIMITS.values .. " values") end
    c.values = c.values - count
    if not target.memberships then return nil, errors.new({ kind = errors.INTERNAL, message = "predicate memberships are unresolved", details = { code = "memberships_unresolved" } }) end
    local keys: { string } = {}
    for principal, memberships in pairs(target.memberships) do
        for group in pairs(wanted) do
            if memberships[group] then keys[#keys + 1] = principal; break end
        end
    end
    table.sort(keys)
    return { kind = "member", column = target.column, set = target.set, keys = keys }, nil
end

local function leaf(c: types.FilterCompilation, n: { [string]: unknown }): (types.Predicate?, error?)
    for k in pairs(n) do
        if not LEAF_KEYS[k] then return nil, invalid("filter leaf has unknown key " .. tostring(k)) end
    end
    local field, op = n.field, n.op
    if type(field) ~= "string" then return nil, invalid("filter leaf needs a field") end
    if type(op) ~= "string" then return nil, invalid("filter leaf on " .. field .. " needs an op") end
    if n.ctx ~= nil and type(n.ctx) ~= "table" then return nil, invalid("filter leaf on " .. field .. " takes ctx as an object") end
    if c.leaves < 1 then return nil, invalid("a filter tree holds at most " .. M.LIMITS.leaves .. " leaves") end
    c.leaves = c.leaves - 1
    local target, err = c.resolve(field, n.ctx :: { [string]: string }?)
    if err or not target then return nil, err or invalid("unknown field " .. field) end
    local label = field .. " " .. op
    if target.column == "item_id" and op ~= "eq" and op ~= "in" then return nil, invalid("id filters by eq or in") end
    if op == "member_of" then return member_of(c, target, label, n.value) end
    if op == "is_state" then
        if not target.state_column then return nil, invalid(label .. " requires a declared indexed field") end
        if n.value ~= "absent" and n.value ~= "cleared" and n.value ~= "provided" then return nil, invalid(label .. " takes absent, cleared or provided") end
        return { kind = "state", column = target.state_column, value = n.value :: string }, nil
    end
    if (RANGE[op] or op == "between") and target.order then target = target.order end
    local list: { types.ColumnValue }
    if op == "is_null" then
        if type(n.value) ~= "boolean" then return nil, invalid(label .. " takes true or false") end
        list = { n.value :: boolean }
    else
        if target.set then
            if op ~= "has" and op ~= "in" and op ~= "nin" then
                return nil, invalid(label .. ": sets filter by has, in, nin or is_null")
            end
        elseif RANGE[op] or op == "between" then
            if target.kind ~= "number" and target.shape.form ~= "time" then return nil, invalid(label .. " applies to ordered fields") end
        elseif op ~= "eq" and op ~= "neq" and op ~= "in" and op ~= "nin" and op ~= "starts_with" and op ~= "contains" then
            return nil, invalid("unknown filter op " .. op)
        end
        if op == "in" or op == "nin" or op == "between" then
            local normalized, err = many(c, target, label, n.value)
            if err or not normalized then return nil, err end
            if op == "between" then
                if #normalized ~= 2 then return nil, invalid(label .. " takes [low, high]") end
                if normalized[1] > normalized[2] then return nil, invalid(label .. " takes [low, high] in order") end
            end
            list = normalized
        else
            local value: types.ColumnValue?, err: error?
            if op == "starts_with" or op == "contains" then value, err = text_operand(c, target, label, n.value)
            else value, err = one(c, target, label, n.value) end
            if err or value == nil then return nil, err end
            list = { value }
        end
    end
    local kind = target.set and "set" or target.column == "item_id" and "id" or "column"
    return { kind = kind, column = target.column, op = op, values = list,
        upper = op == "starts_with" and prefix_end(list[1] :: string) or nil }, nil
end

local function node(c: types.FilterCompilation, raw: unknown, depth: integer, hop: integer): (types.Predicate?, error?)
    if depth > M.LIMITS.depth then return nil, invalid("a filter tree nests at most " .. M.LIMITS.depth .. " levels") end
    if type(raw) ~= "table" then return nil, invalid("a filter node must be an object") end
    local n = raw :: { [string]: unknown }
    local connective: string? = nil
    for _, name in ipairs({ "and", "or", "not" }) do
        if n[name] ~= nil then
            if connective or next(n, next(n)) ~= nil then return nil, invalid("a filter node holds one of and, or, not or a leaf") end
            connective = name
        end
    end
    if not connective then
        if next(n) == nil then return nil, invalid("a filter node holds one of and, or, not or a leaf") end
        if n.awaiting ~= nil then
            if n.awaiting ~= true or next(n, next(n)) ~= nil then return nil, invalid("awaiting stands alone and takes true") end
            if c.leaves < 1 then return nil, invalid("too many filter leaves") end
            c.leaves = c.leaves - 1
            if not c.reader.awaiting then return nil, invalid("awaiting requires an item query") end
            return { kind = "awaiting" }, nil
        end
        if n.match ~= nil then
            if next(n, next(n)) ~= nil then return nil, invalid("match stands alone in its node") end
            if c.leaves < 1 then return nil, invalid("too many filter leaves") end
            c.leaves = c.leaves - 1
            if not c.hooks then return nil, invalid("search is unavailable in this predicate") end
            return c.hooks.search(c.reader, n.match, c.resolve)
        end
        if n.history ~= nil then
            if next(n, next(n)) ~= nil then return nil, invalid("a history condition stands alone in its node") end
            if c.leaves < 1 then return nil, invalid("a filter tree holds at most " .. M.LIMITS.leaves .. " leaves") end
            c.leaves = c.leaves - 1
            return filter_history.compile(c.operands, c.resolve, n.history)
        end
        if n.rel ~= nil or n.children ~= nil then
            if c.leaves < 1 then return nil, invalid("a filter tree holds at most " .. M.LIMITS.leaves .. " leaves") end
            c.leaves = c.leaves - 1
            local relation, err = filter_relation.parse(c.relations, n, hop)
            if err or not relation then return nil, err end
            if n.where ~= nil then
                local inner, ierr = node(c, n.where, depth + 1, hop + 1)
                if ierr or not inner then return nil, ierr end
                relation.where = inner
            end
            return relation, nil
        end
        return leaf(c, n)
    end
    if connective == "not" then
        local inner, err = node(c, n["not"], depth + 1, hop)
        if err or not inner then return nil, err end
        return { kind = "not", child = inner :: types.PredicateChild }, nil
    end
    local list = n[connective]
    if type(list) ~= "table" or #(list :: { unknown }) == 0 then return nil, invalid(connective .. " needs a list of nodes") end
    local children: { types.PredicateChild } = {}
    for i, child in ipairs(list :: { unknown }) do
        local inner, err = node(c, child, depth + 1, hop)
        if err or not inner then return nil, err end
        children[i] = inner
    end
    return { kind = connective == "and" and "and" or "or", children = children }, nil
end

function M.compile(where: unknown, env: types.FilterEnvironment, hooks: types.PredicateHooks?): (types.Predicate?, error?)
    return node({ reader = env.reader, operands = env.operands or { actor = env.reader.actor }, hooks = hooks, relations = env.relations, resolve = env.resolve,
        leaves = M.LIMITS.leaves, values = M.LIMITS.values }, where, 1, 0)
end

return M
