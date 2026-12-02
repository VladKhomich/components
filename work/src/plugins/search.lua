-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local contract = require("contract")
local catalog = require("catalog")
local types = require("types")
local failure = require("failure")
local local_types = require("local_types")
local M = {}

local RESOLVER = "kickside.work:search_resolver"

function M.open(id: string): (local_types.SearchClient?, error?)
    local definition, err = contract.get(RESOLVER)
    if err or not definition then return nil, err end
    local client, refusal = definition:open(id)
    return (client :: unknown) :: local_types.SearchClient?, refusal
end

function M.validate_scope(compiled: types.Compiled, choice: types.PluginSelection): error?
    local err = domain.validate_reads(compiled, choice.reads, true)
    if err then return err end
    local _, open_err = M.open(choice.id)
    return open_err
end

function M.admit(reader: types.Reader): ({ types.PluginSelection }?, error?)
    local choices: { types.PluginSelection } = {}
    for _, id in ipairs(reader.search or {}) do
        local choice, err = catalog.selection(reader.plugins, id, "search_resolvers")
        if err then return nil, err end
        if choice then
            if not reader.allows(choice.access) then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "Search scope access denied",
                    details = { code = "scope_access_denied" } })
            end
            if reader.scope_fence and choice.projection then
                local err = reader.scope_fence(choice.projection)
                if err then return nil, err end
            end
            if reader.search_model then
                local err = domain.validate_reads(reader.search_model, choice.reads)
                if err then return nil, err end
            end
            choices[#choices + 1] = choice
        end
    end
    if #choices == 0 then return nil, failure.invalid("Board declares no activated search resolver", { code = "search_unavailable" }) end
    return choices, nil
end

function M.resolve_ids(client: local_types.SearchClient, id: string, request: types.SearchRequest): (types.SearchMatch?, error?)
    local match, err = client:resolve_ids(request)
    if err then return nil, errors.wrap(err, "search " .. id) end
    if not match or type(match.ids) ~= "table" or #match.ids > request.limit then
        return nil, failure.invalid("Search returned an invalid number of ids", { code = "search_result_invalid" })
    end
    for _, item in ipairs(match.ids) do
        if type(item) ~= "string" or #item == 0 or #item > 256 then
            return nil, failure.invalid("Search returns item ids", { code = "search_result_invalid" })
        end
    end
    return match, nil
end

function M.predicate(reader: types.Reader, text: unknown, _resolve: types.Resolver): (types.Predicate?, error?)
    local err = domain.validate_text(text)
    if err then return nil, err end
    if not reader.search_ids then
        local _, err = M.admit(reader)
        if err then return nil, err end
    end
    return domain.predicate(reader, text :: string)
end

return M
