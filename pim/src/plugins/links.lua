-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The host and admitted plugins resolve link ids in the caller's frame.
local contract = require("contract")
local plugins = require("plugins")
local security = require("security")
local types = require("types")

local M = {}

local CONTRACT = "kickside.pim:link_target"
local BUILT_INS: { [string]: types.LinkKindOption } = {
    asset = { kind = "asset", binding = "kickside.pim.binding:asset_target", title = "Product media" },
    component = { kind = "component", binding = "kickside.pim.binding:component_target", title = "Component" },
}
M.BUILT_INS = BUILT_INS

type Instance = {
    resolve: (self: Instance, request: types.JsonObject) -> (unknown, error?),
    describe: (self: Instance, request: types.JsonObject) -> (unknown, error?),
}

local function unavailable(kind: string, message: string, cause: error?): error
    if cause then return errors.wrap(cause, "link kind " .. kind .. ": " .. message) end
    return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "link kind " .. kind .. ": " .. message,
        details = { code = "contract_unavailable" }, cause = cause })
end

function M.kinds(admitted: plugins.Seams): { types.LinkKindOption }
    local out: { types.LinkKindOption } = {}
    for _, link in pairs(BUILT_INS) do out[#out + 1] = link end
    for _, claim in pairs(admitted.claims) do
        if claim.link and not claim.conflicting then out[#out + 1] = claim.link end
    end
    table.sort(out, function(a, b) return a.kind < b.kind end)
    return out
end

local function open(kind: string, owner: string?): (Instance?, error?)
    local target: types.LinkKindOption? = BUILT_INS[kind]
    if not target and owner then
        local described, err = plugins.load(owner)
        if err or not described then return nil, err end
        for _, link in ipairs(described.link_kinds) do
            if link.kind == kind then target = link; break end
        end
    end
    if not target then return nil, errors.new({ kind = errors.INVALID, message = "unknown link kind " .. kind, details = { code = "unknown_link_kind", kind = kind } }) end
    local def, derr = contract.get(CONTRACT)
    if derr then return nil, errors.wrap(derr, "link target contract unavailable") end
    if not def then return nil, errors.new({ kind = errors.UNAVAILABLE, message = "link target contract unavailable", details = { code = "contract_unavailable" } }) end
    local instance, oerr = def:with_actor(security.actor()):with_scope(security.scope()):open(target.binding)
    if oerr then return nil, unavailable(kind, "binding " .. target.binding .. " open failed", oerr) end
    if not instance then return nil, unavailable(kind, "binding " .. target.binding .. " open returned no client") end
    return instance :: Instance, nil
end

local function field(answer: unknown, name: string): unknown
    if type(answer) ~= "table" then return nil end
    return (answer :: { [string]: unknown })[name]
end

-- resolve answers which of ids exist and are visible to the caller.
function M.resolve(kind: string, catalog_id: string, ids: { string }, owner: string?): ({ [string]: boolean }?, error?)
    local instance, err = open(kind, owner)
    if err or not instance then return nil, err end
    local answer, rerr = instance:resolve({ catalog_id = catalog_id, ids = ids })
    if rerr then return nil, unavailable(kind, "resolve failed", rerr) end
    local present = field(answer, "ids")
    if type(present) ~= "table" then return nil, unavailable(kind, "resolve answered without ids") end
    local out: { [string]: boolean } = {}
    for _, id in ipairs(present :: { unknown }) do
        if type(id) ~= "string" then return nil, unavailable(kind, "resolve answered a non-string id") end
        out[id] = true
    end
    return out, nil
end

-- describe answers the label and data of the ids the owner describes; an id it
-- leaves out is one it no longer knows.
function M.describe(kind: string, catalog_id: string, ids: { string }, owner: string?): ({ [string]: types.LinkTarget }?, error?)
    local instance, err = open(kind, owner)
    if err or not instance then return nil, err end
    local answer, derr = instance:describe({ catalog_id = catalog_id, ids = ids })
    if derr then return nil, unavailable(kind, "describe failed", derr) end
    local targets = field(answer, "targets")
    if type(targets) ~= "table" then return nil, unavailable(kind, "describe answered without targets") end
    local out: { [string]: types.LinkTarget } = {}
    for id, raw in pairs(targets :: { [unknown]: unknown }) do
        if type(id) ~= "string" or type(raw) ~= "table" or type((raw :: { [string]: unknown }).label) ~= "string" then
            return nil, unavailable(kind, "describe answered a target without a label")
        end
        local t = raw :: { [string]: unknown }
        if t.data ~= nil and type(t.data) ~= "table" then return nil, unavailable(kind, "describe answered data that is not an object") end
        out[id] = { label = t.label :: string, data = t.data :: types.JsonObject? }
    end
    return out, nil
end

return M
