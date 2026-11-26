-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local types = require("types")

local shape = require("shape")
local failure = require("failure")
local registry = require("registry")
local M = {}

local TYPE_ENTRY = "kickside.pim.type"
local BUILTINS = "kickside.pim.types"
local ATTRIBUTE_TYPE = "kickside.pim:attribute_type"


local function unavailable(fn: string, message: string, cause: error?): error
    if cause then return failure.coded(errors.wrap(cause, "attribute type " .. fn .. " " .. message), "contract_unavailable") end
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "attribute type " .. fn .. " " .. message,
        details = { code = "contract_unavailable" }, cause = cause })
end

-- results answers the results list of one call, checked to be a list of
-- tables as long as the values.
local function results(fn: string, method: "normalize" | "validate", config: types.JsonObject, values: { unknown }): ({ { [string]: unknown } }?, error?)
    local request: types.TypeFunctionRequest = { config = config, values = values }
    local definition, derr = contract.get(ATTRIBUTE_TYPE)
    if derr or not definition then return nil, unavailable(fn, "contract unavailable", derr) end
    local opened, oerr = definition:open(fn)
    if oerr or not opened or not contract.is(opened, ATTRIBUTE_TYPE) then
        return nil, unavailable(fn, "binding unavailable", oerr)
    end
    local binding = opened :: types.TypeBinding
    local out, err = binding[method](binding, request)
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
    local list, err = results(fn, "normalize", config, values)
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
    local list, err = results(fn, "validate", config, values)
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

local function builtin(entry: registry.Entry): types.TypeMeta
    return (entry.meta :: unknown) :: types.TypeMeta
end

function M.load(id: string): (types.TypeMeta?, error?)
    if id:match("^([^:]+):[^:?]+$") == BUILTINS then
        local entry, err = registry.get(id)
        if err and err:kind() ~= errors.NOT_FOUND then return nil, failure.coded(err, "contract_unavailable") end
        if entry and entry.meta and entry.meta.type == TYPE_ENTRY then return builtin(entry), nil end
    end
    return nil, failure.invalid("unknown type " .. id, { code = "unknown_type", entry = id })
end

function M.find(): ({ types.TypeOption }?, error?)
    local entries, err = registry.find({ [".ns"] = BUILTINS, [".kind"] = "registry.entry", ["meta.type"] = TYPE_ENTRY })
    if err then return nil, failure.coded(err, "contract_unavailable") end
    local out: { types.TypeOption } = {}
    for _, entry in ipairs(entries or {}) do
        local meta = builtin(entry)
        out[#out + 1] = { id = tostring(entry.id), title = entry.meta.title :: string, form = meta.form,
            indexes = meta.indexes or { "none" }, target = meta.target, config_schema = meta.config_schema }
    end
    table.sort(out, function(a: types.TypeOption, b: types.TypeOption): boolean return a.id < b.id end)
    return out, nil
end

return M
