-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Type functions: a kickside.pim.type may name a normalize and a validate
-- function. Both are pure and batched per attribute: { config, values[] } ->
-- { results[] }, one result per value in order. A command calls them once per
-- attribute, as the caller. An out-of-shape answer makes the command unavailable;
-- a function failure retains its native classification.
local funcs = require("funcs")
local types = require("types")

local shape = require("shape")
local failure = require("failure")
local registry = require("registry")
local M = {}

local TYPE_ENTRY = "kickside.pim.type"


local function unavailable(fn: string, message: string, cause: error?): error
    if cause then return errors.wrap(cause, "type function " .. fn .. " " .. message) end
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "type function " .. fn .. " " .. message,
        details = { code = "contract_unavailable" }, cause = cause })
end

-- results answers the results list of one call, checked to be a list of
-- tables as long as the values.
local function results(fn: string, config: types.JsonObject, values: { unknown }): ({ { [string]: unknown } }?, error?)
    local request: types.TypeFunctionRequest = { config = config, values = values }
    local out, err = funcs.new():call(fn, request)
    if err then return nil, unavailable(fn, "failed", err) end
    if type(out) ~= "table" or type((out :: { [string]: unknown }).results) ~= "table" then return nil, unavailable(fn, "answered no results list") end
    local list = (out :: { [string]: unknown }).results :: { unknown }
    if shape.array_length(list) ~= #values then return nil, unavailable(fn, "answered " .. #list .. " results for " .. #values .. " values") end
    local typed: { { [string]: unknown } } = {}
    for i, r in ipairs(list) do
        if type(r) ~= "table" then return nil, unavailable(fn, "answered a result that is not an object") end
        typed[i] = r :: { [string]: unknown }
    end
    return typed, nil
end

-- normalize refines values through fn: each result carries the refined value
-- or the error that refuses the value.
function M.normalize(fn: string, config: types.JsonObject, values: { unknown }): ({ types.Normalized }?, error?)
    local list, err = results(fn, config, values)
    if err or not list then return nil, err end
    local out: { types.Normalized } = {}
    for i, r in ipairs(list) do
        if r.error ~= nil and r.value ~= nil then return nil, unavailable(fn, "answered both a value and an error") end
        if r.error ~= nil then
            if type(r.error) ~= "string" or r.error == "" then return nil, unavailable(fn, "answered an error that is not a message") end
            out[i] = { error = r.error :: string }
        elseif r.value ~= nil then
            out[i] = { value = r.value }
        else
            return nil, unavailable(fn, "answered a result without a value or an error")
        end
    end
    return out, nil
end

-- validate answers the findings of each value through fn.
function M.validate(fn: string, config: types.JsonObject, values: { unknown }): ({ { types.TypeFinding } }?, error?)
    local list, err = results(fn, config, values)
    if err or not list then return nil, err end
    local out: { { types.TypeFinding } } = {}
    for i, r in ipairs(list) do
        if not shape.findings(r.findings) then return nil, unavailable(fn, "answered a result without a findings list") end
        local findings: { types.TypeFinding } = {}
        for _, f in ipairs(r.findings :: { unknown }) do
            if type(f) ~= "table" or type((f :: { [string]: unknown }).message) ~= "string" then return nil, unavailable(fn, "answered a finding without a message") end
            local t = f :: { [string]: unknown }
            if t.code ~= nil and type(t.code) ~= "string" then return nil, unavailable(fn, "answered a finding code that is not a string") end
            findings[#findings + 1] = { code = t.code :: string?, message = t.message :: string }
        end
        out[i] = findings
    end
    return out, nil
end

-- load_type reads and checks the type entry id.
function M.load(id: string): (types.TypeMeta?, error?)
    local entry, err = registry.get(id)
    if err and err:kind() ~= errors.NOT_FOUND then return nil, errors.wrap(err, "type lookup " .. id) end
    if not entry then return nil, failure.invalid("unknown type " .. id, { code = "unknown_type", entry = id }) end
    local meta = entry.meta
    if type(meta) ~= "table" then return nil, failure.invalid(id .. " is not an attribute type") end
    local m = meta :: { [string]: unknown }
    if m.type ~= TYPE_ENTRY or type(m.form) ~= "string" then return nil, failure.invalid(id .. " is not an attribute type") end
    local indexes: { string }? = nil
    if type(m.indexes) == "table" then
        local list: { string } = {}
        for _, k in ipairs(m.indexes :: { unknown }) do
            if type(k) == "string" then list[#list + 1] = k end
        end
        indexes = list
    end
    local config_schema: types.JsonObject? = nil
    if m.config_schema ~= nil then
        if type(m.config_schema) ~= "table" or (m.config_schema :: { [string]: unknown }).type ~= "object" then
            return nil, failure.invalid(id .. " config_schema must describe an object")
        end
        config_schema = m.config_schema :: types.JsonObject
    end
    local functions: types.TypeFunctions? = nil
    if m.functions ~= nil then
        if type(m.functions) ~= "table" then return nil, failure.invalid(id .. " functions must name normalize and validate entries") end
        local f = m.functions :: { [string]: unknown }
        for _, name in ipairs({ "normalize", "validate" }) do
            if f[name] ~= nil and (type(f[name]) ~= "string" or f[name] == "") then return nil, failure.invalid(id .. " functions." .. name .. " must be a function id") end
        end
        functions = { normalize = f.normalize :: string?, validate = f.validate :: string? }
    end
    return { type = TYPE_ENTRY, form = m.form :: string, indexes = indexes, target = type(m.target) == "string" and m.target :: string or nil,
        config_schema = config_schema, functions = functions }, nil
end

-- find_types lists every declared attribute type the caller may read, with
-- the title its entry carries, in id order. A declaration the engine refuses
-- is listed with its problem, so a broken module shows instead of vanishing.
function M.find(): ({ types.TypeOption }?, error?)
    local entries, err = registry.find({ [".kind"] = "registry.entry", ["meta.type"] = TYPE_ENTRY })
    if err then return nil, errors.wrap(err, "type lookup failed") end
    local out: { types.TypeOption } = {}
    for _, e in ipairs(entries or {}) do
        local id = tostring(e.id)
        local raw = type(e.meta) == "table" and e.meta :: { [string]: unknown } or {}
        local title = type(raw.title) == "string" and raw.title :: string or nil
        local meta, lerr = M.load(id)
        if lerr and lerr:kind() ~= errors.INVALID then return nil, lerr end
        if lerr or not meta then
            out[#out + 1] = { id = id, title = title, form = "", indexes = {}, problem = tostring(lerr) }
        else
            out[#out + 1] = { id = id, title = title, form = meta.form, indexes = meta.indexes or { "none" }, target = meta.target, config_schema = meta.config_schema }
        end
    end
    table.sort(out, function(a: types.TypeOption, b: types.TypeOption): boolean return a.id < b.id end)
    return out, nil
end

return M
