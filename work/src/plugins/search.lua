-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local search_text = require("search_text")
local contract = require("contract")
local catalog = require("catalog")
local types = require("types")
local rules = require("rules")
local local_types = require("local_types")
local M = {}

local RESOLVER = "kickside.work:search_resolver"

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

function M.open(id: string): (local_types.SearchClient?, error?)
    local definition, err = contract.get(RESOLVER)
    if err or not definition then return nil, err end
    local client, refusal = definition:open(id)
    return (client :: unknown) :: local_types.SearchClient?, refusal
end

-- A shared lexical index may use only fields readable by every board reader.
local function validate_reads(compiled: types.Compiled, reads: { string }, adopting: boolean?): error?
    if #reads == 0 then return nil end
    local fields: { [string]: types.Field } = {}
    local by_id: { [integer]: types.Field } = {}
    for _, field in ipairs(compiled.fields) do
        fields[field.code], by_id[field.id] = field, field
    end
    local subject = { compiled = compiled, model = { fields = fields, by_id = by_id } } :: types.Board
    for _, code in ipairs(reads) do
        local field = fields[code]
        if not field then return invalid("search_field_unknown", "search reads unknown field " .. code) end
        if not rules.field(subject, field, "read", nil) then
            if not adopting then return rules.denied(code) end
            return invalid("search_field_restricted", "search input must be readable by every board reader: " .. code)
        end
    end
    return nil
end

function M.validate_scope(compiled: types.Compiled, choice: types.PluginSelection): error?
    local err = validate_reads(compiled, choice.reads, true)
    if err then return err end
    local _, open_err = M.open(choice.id)
    return open_err
end

local function admitted(reader: types.Reader): ({ types.PluginSelection }?, error?)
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
                local err = validate_reads(reader.search_model, choice.reads)
                if err then return nil, err end
            end
            choices[#choices + 1] = choice
        end
    end
    if #choices == 0 then return nil, invalid("search_unavailable", "Board declares no activated search resolver") end
    return choices, nil
end

local function validate_text(text: unknown): error?
    if type(text) ~= "string" or #text == 0 or #text > 4096 then return invalid("invalid_match", "match holds 1..4096 bytes") end
    if not search_text.fold(text) then return invalid("invalid_match", "match is UTF-8 text without NUL bytes") end
    return nil
end

function M.prepare(reader: types.Reader, snapshot: types.Board, matches: { [string]: boolean }): (types.SearchResults?, error?)
    local choices, err = admitted(reader)
    if err or not choices then return nil, err end
    local prepared: types.SearchResults = { scopes = {} }
    for _, choice in ipairs(choices) do
        local client, err = M.open(choice.id)
        if err or not client then return nil, err end
        local by_match: { [string]: types.SearchMatch } = {}
        for text in pairs(matches) do
            local invalid_text = validate_text(text)
            if invalid_text then return nil, invalid_text end
            local match, err = client:resolve_ids({ board_id = reader.board_id, query = text, limit = 1000,
                stamp = { generation = snapshot.generation, as_of = snapshot.applied_seq }, restricted = snapshot.compiled.visibility ~= nil })
            if err then return nil, errors.wrap(err, "search " .. choice.id) end
            if not match or type(match.ids) ~= "table" or #match.ids > 1000 then
                return nil, invalid("search_result_invalid", "Search returns at most 1000 ids")
            end
            for _, id in ipairs(match.ids) do
                if type(id) ~= "string" or #id == 0 or #id > 256 then return nil, invalid("search_result_invalid", "Search returns item ids") end
            end
            by_match[text] = match
            if match.incomplete then prepared.incomplete = true end
        end
        prepared.scopes[choice.id] = by_match
    end
    return prepared, nil
end

function M.predicate(reader: types.Reader, text: unknown, _resolve: types.Resolver): (types.Predicate?, error?)
    local err = validate_text(text)
    if err then return nil, err end
    local parts: { types.PredicateChild } = {}
    if reader.search_ids then
        for _, id in ipairs(reader.search or {}) do
            local by_match = reader.search_ids.scopes[id]
            if by_match then
                local found = by_match[text :: string]
                if not found then return nil, invalid("search_unavailable", "Search inputs changed during compilation") end
                parts[#parts + 1] = { kind = "match", ids = found.ids, incomplete = found.incomplete }
            end
        end
    else
        local choices, err = admitted(reader)
        if err or not choices then return nil, err end
        for _ in ipairs(choices) do parts[#parts + 1] = { kind = "match", ids = {} } end
    end
    return { kind = "or", children = parts }, nil
end

return M
