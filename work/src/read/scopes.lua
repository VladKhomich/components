-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry_values = require("registry_values")
-- Scope declarations: a kickside.work.scope registry entry names a plugin table in
-- the board database and the columns items may be filtered by. Declarations hold
-- identifiers only; Work writes the SQL.
local registry = require("registry")
local sql = require("sql")
local search_text = require("search_text")
local search = require("search")
local types = require("types")
local read_types = require("read_types")
local threads = require("threads")
local plugins = require("plugins")

local M = {}

local function invalid(message: string): error
    return errors.new({ details = { code = "unknown_scope" }, kind = errors.INVALID, message = message })
end

function M.fence(board_id: string, projection: types.ScopeProjection, min_seq: integer): (read_types.ProjectionPosition?, error?)
    local pair, err = threads.projection_cursor(board_id, projection.kind, "kickside.work.plugin:" .. projection.plugin)
    if err and not errors.is(err, errors.NOT_FOUND) then return nil, err end
    local cursor = pair and pair.cursor
    local last_seq = cursor and cursor.last_seq or 0
    if last_seq < min_seq then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "plugin projection has not reached seq " .. min_seq,
            details = { code = "projection_pending", min_seq = min_seq, applied_seq = last_seq } })
    end
    return cursor, nil
end

function M.load(id: string): (types.Scope?, error?)
    local entry, err = registry.get(id)
    if err and err:kind() ~= errors.NOT_FOUND then return nil, err end
    if not entry then return nil, invalid("unknown scope " .. id) end
    return search.parse_scope(id, registry_values.canonical(entry.meta))
end

-- write_search replaces one plugin-owned search projection row. The plugin
-- owns the table and supplies its transaction and original text.
function M.write_search(tx: sql.DB | sql.Transaction, id: string, board_id: string, item_id: string,
    text: { [string]: string }): error?
    local scope, err = M.load(id)
    if err or not scope then return err end
    if #scope.match == 0 then return invalid(id .. " has no SQL search columns") end
    local columns = { scope.board_column, scope.item_column }
    local bindings: { unknown } = { board_id, item_id }
    local marks = { "$1", "$2" }
    local assignments: { string } = {}
    for _, column in ipairs(scope.match) do
        if column == scope.board_column or column == scope.item_column then return invalid("search projection text uses separate columns") end
        local raw = text[column]
        local folded = type(raw) == "string" and search_text.fold(raw) or nil
        if not folded then return invalid(column .. " takes UTF-8 text without NUL bytes") end
        columns[#columns + 1], bindings[#bindings + 1] = column, folded
        marks[#marks + 1] = "$" .. #bindings
        assignments[#assignments + 1] = column .. " = excluded." .. column
    end
    local _, write_err = tx:execute("INSERT INTO " .. scope.table .. " (" .. table.concat(columns, ", ") .. ") VALUES ("
        .. table.concat(marks, ", ") .. ") ON CONFLICT (" .. scope.board_column .. ", " .. scope.item_column
        .. ") DO UPDATE SET " .. table.concat(assignments, ", "), bindings)
    return write_err
end

-- admit loads every scope a query names and checks the reader's access to
-- each. Callers admit before opening a read transaction, keeping security calls
-- outside it.
function M.admit(r: types.Reader, queries: { types.ScopeQuery }?): ({ read_types.AdmittedScope }?, error?)
    local out: { read_types.AdmittedScope } = {}
    for _, sq in ipairs(queries or {}) do
        if type(sq) ~= "table" or type(sq.id) ~= "string" then return nil, invalid("a scope query names its scope id") end
        local seam_err = plugins.seam(sq.id, r.plugins or {}, false, "scope")
        if seam_err then return nil, seam_err end
        local scope, err = M.load(sq.id)
        if err or not scope then return nil, err end
        if not r.allows(scope.access) then
            return nil, errors.new({ details = { code = "scope_access_denied" }, kind = errors.PERMISSION_DENIED, message = "scope " .. scope.id .. " needs " .. scope.access .. " access" })
        end
        if scope.projection and r.scope_fence then
            local pending = r.scope_fence(scope.projection)
            if pending then return nil, pending end
        end
        out[#out + 1] = { scope = scope, where = sq.where or {} }
    end
    return out, nil
end

-- value checks one filter value against the column's declared type.
function M.value(f: types.ScopeFilter, raw: unknown): types.ColumnValue?
    if f.type == "integer" then
        if type(raw) == "number" then return math.tointeger(raw) end
        return nil
    end
    if type(raw) == "string" then return raw end
    return nil
end

return M
