-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local catalog = require("catalog")
local search = require("search")
local contract = require("contract")
local types = require("types")
local local_types = require("local_types")
local M = {}

local SCOPE = "kickside.work:scope"
local PAGE = 200
M.VERIFICATION_LIMIT = 5000

local invalid = failure.invalid_code

local function unavailable(): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "Scope binding is unavailable", details = { code = "scope_unavailable" } })
end

local function unopenable(err: error, unavailable_code: string): boolean
    local kind, code = err:kind(), (err:details() or {}).code
    return kind == errors.NOT_FOUND or kind == errors.PERMISSION_DENIED or code == unavailable_code or code == "plugin_not_admitted"
end

function M.open(id: string): (local_types.ScopeClient?, error?)
    local definition, err = contract.get(SCOPE)
    if err or not definition then return nil, err or unavailable() end
    local client, refusal = definition:open(id)
    if refusal or not client then return nil, refusal or unavailable() end
    return (client :: unknown) :: local_types.ScopeClient, nil
end

local function validate_params(choice: types.PluginSelection, params: types.ScopeParams?): error?
    if type(params) ~= "table" then return invalid("invalid_query", "scope filters take an object") end
    local filters = choice.filters or {}
    for name, ops in pairs(params) do
        local declared = filters[name]
        if type(declared) ~= "table" or type(declared.ops) ~= "table" or type(ops) ~= "table" then
            return invalid("invalid_query", "undeclared or malformed scope filter " .. tostring(name))
        end
        for op, raw in pairs(ops) do
            local allowed = false
            for _, candidate in ipairs(declared.ops) do if candidate == op then allowed = true; break end end
            if not allowed then return invalid("invalid_query", "scope filter " .. name .. " does not take " .. tostring(op)) end
            local values = op == "in" and (type(raw) == "table" and raw :: { unknown } or {}) or { raw }
            if #values == 0 then return invalid("invalid_query", "scope filter " .. name .. " needs a value") end
            for _, v in ipairs(values) do
                if not ((declared.type == "integer" and type(v) == "number" and math.tointeger(v) ~= nil)
                    or (declared.type == "text" and type(v) == "string")) then
                    return invalid("invalid_query", "scope filter " .. name .. " takes " .. tostring(declared.type) .. " values")
                end
            end
        end
    end
    return nil
end

function M.admit(reader: types.Reader, query: types.ScopeQuery): (types.PluginSelection?, error?)
    if type(query) ~= "table" or type(query.id) ~= "string" then return nil, invalid("unknown_scope", "a scope query names its binding id") end
    local choice, err = catalog.selection(reader.plugins, query.id, "scopes")
    if err then return nil, err end
    if not choice then
        local client, open_err = M.open(query.id)
        if open_err and not unopenable(open_err, "scope_unavailable") then return nil, open_err end
        if client then return nil, invalid("plugin_seam_unowned", "scope requires its declared plugin") end
        return nil, invalid("unknown_scope", "unknown scope " .. query.id)
    end
    if not reader.allows(choice.access) then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "scope access denied", details = { code = "scope_access_denied" } })
    end
    local param_err = validate_params(choice, query.where or {})
    if param_err then return nil, param_err end
    if choice.projection and reader.scope_fence then
        local fence_err = reader.scope_fence(choice.projection)
        if fence_err then return nil, fence_err end
    end
    return choice, nil
end

function M.validate_adoption(compiled: types.Compiled, id: string): error?
    local scope, err = catalog.selection(compiled.plugins, id, "scopes")
    if err then return err end
    if scope then
        local _, err = M.open(id)
        return err
    end
    local lexical, err = catalog.selection(compiled.plugins, id, "search_resolvers")
    if err then return err end
    if lexical then return search.validate_scope(compiled, lexical) end
    local client, open_err = M.open(id)
    if open_err and not unopenable(open_err, "scope_unavailable") then return open_err end
    local found = client ~= nil
    if not found then
        local resolver, search_err = search.open(id)
        if search_err and not unopenable(search_err, "search_resolver_unavailable") then return search_err end
        found = resolver ~= nil
    end
    local code = found and "plugin_seam_in_use" or "unknown_scope"
    return invalid(code, "Scope " .. id .. " requires its declared plugin")
end

function M.match(id: string, board: types.Board, params: types.ScopeParams?, remaining: integer,
    expired: () -> boolean): (local_types.ScopePages?, error?)
    local client, err = M.open(id)
    if err or not client then return nil, err end
    local request: types.ScopeRequest = { board_id = board.board_id,
        stamp = { as_of = board.applied_seq, generation = board.generation }, params = params or table.create(0, 1), limit = PAGE }
    local batches: { { string } } = {}
    local seen: { [string]: boolean } = {}
    while remaining > 0 and not expired() do
        request.limit = math.min(remaining, PAGE)
        local result, err = client:match(request)
        if err and (err:details() or {}).code == "scope_page_changed" then
            return { batches = {}, remaining = remaining - request.limit, incomplete = true }, nil
        end
        if err then return nil, err end
        if not result or type(result.ids) ~= "table" or #result.ids > request.limit
            or (result.after and (type(result.after) ~= "string" or result.after == "" or seen[result.after])) then
            return nil, invalid("scope_result_invalid", "scope returned an invalid candidate page")
        end
        for _, item in ipairs(result.ids) do
            if type(item) ~= "string" or #item == 0 or #item > 256 then
                return nil, invalid("scope_result_invalid", "scope must return item ids")
            end
        end
        batches[#batches + 1] = result.ids
        remaining = remaining - request.limit
        if not result.after then return { batches = batches, remaining = remaining }, nil end
        seen[result.after], request.after = true, result.after
    end
    return { batches = batches, remaining = remaining, incomplete = true }, nil
end

return M
