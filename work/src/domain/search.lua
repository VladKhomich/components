-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local search_text = require("search_text")
local registry_values = require("registry_values")
-- Activated search scopes return membership conditions under the caller's authority.
local registry = require("registry")
local contract = require("contract")
local plugins = require("plugins")
local manifests = require("manifests")
local types = require("types")
local rules = require("rules")
local M = {}

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

M.TYPE = "kickside.work.scope"

-- Value types a scope filter column may declare, and the ops each may take.
local OPS: { [string]: boolean } = { eq = true, ["in"] = true, lt = true, lte = true, gt = true, gte = true }
local VALUE_TYPES: { [string]: boolean } = { text = true, integer = true }
local ACCESS: { [string]: boolean } = { read = true, write = true, admin = true }

local function identifier(v: unknown): string?
    if type(v) ~= "string" then return nil end
    if not v:match("^[a-z_][a-z0-9_]*$") or #v > 63 then return nil end
    return v
end

function M.projection(id: string, meta: { [string]: unknown }): (types.ScopeProjection?, error?)
    if meta.projection == nil then return nil, nil end
    if type(meta.projection) ~= "string" or meta.projection == "" or type(meta.plugin) ~= "string" or meta.plugin == "" then
        return nil, invalid("unknown_scope", id .. " projection names a kind on its owning plugin")
    end
    return { plugin = meta.plugin, kind = meta.projection }, nil
end

function M.parse_scope(id: string, meta: unknown): (types.Scope?, error?)
    if type(meta) ~= "table" then return nil, invalid("unknown_scope", id .. " is not a work scope") end
    local m = meta :: { [string]: unknown }
    if m.type ~= M.TYPE then return nil, invalid("unknown_scope", id .. " is not a work scope") end
    local projection, perr = M.projection(id, m)
    if perr then return nil, perr end
    local table_name, board_column, item_column = identifier(m.table), identifier(m.board_column), identifier(m.item_column)
    if not table_name or not board_column or not item_column then
        return nil, invalid("unknown_scope", id .. " declares table, board_column and item_column as identifiers")
    end
    local access = m.access == nil and "read" or m.access
    if type(access) ~= "string" or not ACCESS[access] then return nil, invalid("unknown_scope", id .. " access is read, write or admin") end
    if type(m.filters) ~= "table" then return nil, invalid("unknown_scope", id .. " declares no filters") end
    local filters: { [string]: types.ScopeFilter } = {}
    for name, raw in pairs(m.filters :: { [unknown]: unknown }) do
        local key = identifier(name)
        if not key or type(raw) ~= "table" then return nil, invalid("unknown_scope", id .. " filter " .. tostring(name) .. " is malformed") end
        local f = raw :: { [string]: unknown }
        local column = identifier(f.column)
        local value_type = f.type
        if not column or type(value_type) ~= "string" or not VALUE_TYPES[value_type] or type(f.ops) ~= "table" then
            return nil, invalid("unknown_scope", id .. " filter " .. key .. " needs a column, a type of text or integer, and ops")
        end
        local ops: { [string]: boolean } = {}
        for _, op in ipairs(f.ops :: { unknown }) do
            if type(op) ~= "string" or not OPS[op] then return nil, invalid("unknown_scope", id .. " filter " .. key .. " names unknown op " .. tostring(op)) end
            ops[op] = true
        end
        filters[key] = { column = column, type = value_type, ops = ops }
    end
    local match: { string } = {}
    if m.match ~= nil then
        if type(m.match) ~= "table" or #m.match == 0 or #m.match > 16 then
            return nil, invalid("unknown_scope", "match declares 1..16 text columns")
        end
        local seen: { [string]: boolean } = {}
        for _, raw in ipairs(m.match) do
            local column = identifier(raw)
            if not column or seen[column] then return nil, invalid("unknown_scope", "match columns are distinct identifiers") end
            match[#match + 1], seen[column] = column, true
        end
    end
    return { id = id, table = table_name, board_column = board_column, item_column = item_column, filters = filters,
        access = access, match = match, projection = projection }, nil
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

function M.validate_scope(compiled: types.Compiled, id: string): error?
    local entry, err = registry.get(id)
    if err or not entry then return err end
    local meta = registry_values.canonical(entry.meta or {})
    local projection, perr = M.projection(id, meta)
    if perr then return perr end
    if projection then
        local manifest, merr = manifests.load(projection.plugin)
        if merr or not manifest then return merr end
        local declared = false
        for _, candidate in ipairs(manifest.projections) do
            if candidate.kind == projection.kind then declared = true; break end
        end
        if not declared then
            return invalid("plugin_scope_projection_unknown", id .. " names an undeclared projection " .. projection.kind)
        end
    end
    if meta.resolve_ids == nil then return nil end
    if type(meta.resolve_ids) ~= "string" then return invalid("unknown_scope", "resolve_ids names a binding") end
    return validate_reads(compiled, (meta.reads or {}) :: { string }, true)
end

local function scope_meta(reader: types.Reader, id: string): ({ [string]: unknown }?, error?)
    local err = plugins.seam(id, reader.plugins, false, "scope")
    if err then return nil, err end
    local entry, rerr = registry.get(id)
    if rerr then return nil, rerr end
    local meta = registry_values.canonical(entry and entry.meta or {})
    if meta.type ~= M.TYPE then return nil, invalid("unknown_scope", id .. " is not a scope") end
    local access = meta.access or "read"
    if access ~= "read" and access ~= "write" and access ~= "admin" then
        return nil, invalid("unknown_scope", "search scope access is read, write or admin")
    end
    if not reader.allows(access :: string) then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "search scope access denied", details = { code = "scope_access_denied" } })
    end
    if reader.scope_fence and (meta.resolve_ids ~= nil or meta.match ~= nil) then
        local projection, perr = M.projection(id, meta)
        if perr then return nil, perr end
        if projection then
            local pending = reader.scope_fence(projection)
            if pending then return nil, pending end
        end
    end
    return meta, nil
end

local function validate_resolver(reader: types.Reader, meta: { [string]: unknown }): error?
    if type(meta.resolve_ids) ~= "string" then return invalid("unknown_scope", "resolve_ids names a binding") end
    local reads = (meta.reads or {}) :: { string }
    if #reads == 0 then return nil end
    if not reader.search_model then return invalid("search_unavailable", "search needs the active schema") end
    return validate_reads(reader.search_model, reads)
end

local function folded_match(text: unknown): (string?, error?)
    if type(text) ~= "string" or #text == 0 or #text > 4096 then return nil, invalid("invalid_match", "match holds 1..4096 bytes") end
    local folded = search_text.fold(text)
    if not folded then return nil, invalid("invalid_match", "match is UTF-8 text without NUL bytes") end
    return folded, nil
end

local function resolve_ids(board: string, id: string, binding: string, text: string, snapshot: types.Board?): (types.SearchMatch?, error?)
    local def, derr = contract.get("kickside.work:search_resolver")
    if derr then return nil, derr end
    if not def then return nil, invalid("search_unavailable", "search resolver contract is unavailable") end
    local context = snapshot and {
        work_search = { board_id = board, scope = id, generation = snapshot.generation, as_of = snapshot.applied_seq,
            restricted = snapshot.compiled.visibility ~= nil },
    }
    local client, cerr = def:open(binding, context)
    if cerr or not client then return nil, cerr end
    local answer, aerr = client:resolve_ids({ board_id = board, query = text, limit = 1000 })
    if aerr then return nil, errors.wrap(aerr :: error, "search " .. id) end
    if type(answer) ~= "table" or type(answer.ids) ~= "table" or #answer.ids > 1000 then
        return nil, invalid("search_result_invalid", "search returns at most 1000 ids")
    end
    local ids: { string } = {}
    for _, item in ipairs(answer.ids) do
        if type(item) ~= "string" or #item == 0 or #item > 256 then return nil, invalid("search_result_invalid", "search returns item ids") end
        ids[#ids + 1] = item
    end
    return { ids = ids, incomplete = answer.incomplete == true or nil }, nil
end

-- A resolver can call Work under the caller, so resolve before holding the read transaction.
function M.prepare(reader: types.Reader, snapshot: types.Board, matches: { [string]: boolean }): (types.SearchResults?, error?)
    local prepared: types.SearchResults = { scopes = {} }
    for _, id in ipairs(reader.search or {}) do
        local meta, err = scope_meta(reader, id)
        if err or not meta then return nil, err end
        if meta.resolve_ids ~= nil then
            local err = validate_resolver(reader, meta)
            if err then return nil, err end
            local by_match: { [string]: types.SearchMatch } = {}
            for text in pairs(matches) do
                local _, match_err = folded_match(text)
                if match_err then return nil, match_err end
                local match, err = resolve_ids(reader.board_id, id, meta.resolve_ids :: string, text, snapshot)
                if err or not match then return nil, err end
                by_match[text] = match
                if match.incomplete then prepared.incomplete = true end
            end
            prepared.scopes[id] = by_match
        end
    end
    return prepared, nil
end

function M.compile(reader: types.Reader, alias: string, text: unknown, position: string, resolve: types.Resolver): (types.Condition?, error?)
    local folded, ferr = folded_match(text)
    if ferr then return nil, ferr end
    local residual = false
    local incomplete: boolean? = nil
    local parts: { string } = {}
    local args: { unknown } = {}
    for _, id in ipairs(reader.search or {}) do
        local meta, err = scope_meta(reader, id)
        if err or not meta then return nil, err end
        if meta.resolve_ids ~= nil then
            local err = validate_resolver(reader, meta)
            if err then return nil, err end
            local ids: { string } = {}
            if not reader.search_definition then
                local by_match = reader.search_ids and reader.search_ids.scopes[id]
                if reader.search_ids then
                    local prepared = by_match and by_match[text :: string]
                    if not prepared then
                        return nil, invalid("search_unavailable", "search inputs changed during compilation")
                    end
                    ids = prepared.ids
                    incomplete = incomplete or prepared.incomplete
                else
                    local resolved, rerr = resolve_ids(reader.board_id, id, meta.resolve_ids :: string, text :: string, nil)
                    if rerr or not resolved then return nil, rerr end
                    ids = resolved.ids
                    incomplete = incomplete or resolved.incomplete
                end
            end
            local marks: { string } = {}
            for _, item in ipairs(ids) do
                marks[#marks + 1] = "?"
                args[#args + 1] = item
            end
            parts[#parts + 1] = #marks == 0 and "1 = 0" or alias .. ".item_id IN (" .. table.concat(marks, ",") .. ")"
        elseif meta.match ~= nil then
            for _, code in ipairs((meta.reads or {}) :: { string }) do
                local _, ferr = resolve(code)
                if ferr then return nil, ferr end
            end
            local scope, serr = M.parse_scope(id, meta)
            if serr or not scope then return nil, serr end
            residual = true
            local columns: { string } = {}
            args[#args + 1] = reader.board_id
            for _, column in ipairs(scope.match) do
                columns[#columns + 1] = position .. "(s." .. column .. ", ?) > 0"
                args[#args + 1] = folded
            end
            parts[#parts + 1] = "EXISTS (SELECT 1 FROM " .. scope.table .. " s WHERE s." .. scope.board_column .. " = ? AND s." .. scope.item_column .. " = " .. alias .. ".item_id AND (" .. table.concat(columns, " OR ") .. "))"
        end
    end
    if #parts == 0 then return nil, invalid("search_unavailable", "board declares no activated search scope") end
    return { sql = "(" .. table.concat(parts, " OR ") .. ")", args = args, residual = residual, incomplete = incomplete }, nil
end
return M
