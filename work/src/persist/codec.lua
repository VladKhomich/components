-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Checked codecs for the module's SQL rows and JSON columns.
local sql = require("sql")
local json = require("json")
local types = require("types")
local error_envelope = require("error_envelope")
local schema = require("schema")
local values = require("values")
local M = {}

local function int(v: unknown): integer?
    if type(v) == "number" then return math.tointeger(v) end
    if type(v) == "string" then return math.tointeger(tonumber(v)) end
    return nil
end

-- text reads a nullable text column.
local function text(v: unknown): string?
    if type(v) == "string" then return v end
    return nil
end

local function missing(column: string): error
    return errors.new({ kind = errors.INTERNAL, message = "work row lacks " .. column, details = { code = "row_corrupt", column = column } })
end

function M.corrupt(message: string): error
    return errors.new({ kind = errors.INTERNAL, message = message, details = { code = "row_corrupt" } })
end

-- need reads a required text column; a missing one means a corrupt row.
local function need(row: types.Row?, column: string): (string?, error?)
    local v = row and row[column]
    if type(v) ~= "string" then return nil, missing(column) end
    return v, nil
end

-- need_int reads a required integer column.
local function need_int(row: types.Row?, column: string): (integer?, error?)
    local v = row and int(row[column])
    if v == nil then return nil, missing(column) end
    return v, nil
end

-- stored decodes a JSON column the module owns.
local function stored<T>(v: unknown, default: T): (T?, error?)
    if v == nil or v == sql.NULL then return default, nil end
    if type(v) ~= "string" or v == "" then return nil, missing("json") end
    local value, err = json.decode(v)
    if err then return nil, error_envelope.wrap(err, "work row holds malformed JSON", { code = "row_corrupt" }) end
    if value == nil then return default, nil end
    return value :: T, nil
end

M.int, M.text, M.need, M.need_int, M.stored = int, text, need, need_int, stored

function M.object(row: types.Row, texts: { string }, integers: { string }, documents: { string }): (types.Row?, error?)
    local out: types.Row = {}
    for key, value in pairs(row) do out[key] = value end
    for _, name in ipairs(texts) do
        local value, err = need(row, name)
        if err then return nil, err end
        out[name] = value
    end
    for _, name in ipairs(integers) do
        local value, err = need_int(row, name)
        if err then return nil, err end
        out[name] = value
    end
    for _, name in ipairs(documents) do
        local value, err = stored(row[name], nil)
        if err then return nil, err end
        if type(value) ~= "table" then return nil, missing(name) end
        out[name] = value
    end
    return out, nil
end

-- compiled checks the stored schema collections before model construction.
function M.compiled(raw: unknown): (types.Compiled?, error?)
    local value, err = stored(raw, nil)
    if err then return nil, err end
    if type(value) ~= "table" then return nil, missing("compiled") end
    local object = value :: types.Row
    for _, name in ipairs({ "fields", "item_types", "relation_types", "processes" }) do
        if type(object[name]) ~= "table" then return nil, missing("compiled." .. name) end
        for _, entry in pairs(object[name] :: types.Row) do
            if type(entry) ~= "table" then return nil, missing("compiled." .. name) end
            local key = name == "fields" and "code" or "id"
            if type((entry :: types.Row)[key]) ~= "string" then return nil, missing("compiled." .. name .. "." .. key) end
            if name == "fields" and int((entry :: types.Row).id) == nil then return nil, missing("compiled.fields.id") end
        end
    end
    return value :: types.Compiled, nil
end

function M.item(row: types.Row): (types.Item?, error?)
    local checked, err = M.object(row,
        { "board_id", "item_id", "type", "state", "category", "path", "life", "created_at", "updated_at" },
        { "number", "process_generation", "visit", "version", "created_seq", "updated_seq" }, { "document", "findings", "process_data" })
    if err or not checked then return nil, err end
    for _, name in ipairs({ "move_id", "parent_id", "rank", "life_at" }) do checked[name] = text(row[name]) end
    checked.moved_out = int(row.moved_out) == 1
    checked.work, checked.process_data = checked.process_data, nil
    local findings = checked.findings :: { invariant: { types.Finding }?, formula: { types.Finding }? }
    checked.findings, checked.formula_findings = findings.invariant, findings.formula
    return checked :: types.Item, nil
end

function M.comment(row: types.Row): (types.CommentRow?, error?)
    local checked, err = M.object(row, { "comment_id", "item_id", "body", "author", "created_at" }, { "version", "deleted" }, { "mentions" })
    if err or not checked then return nil, err end
    checked.deleted = checked.deleted == 1
    checked.edited_at = text(row.edited_at)
    return checked :: types.CommentRow, nil
end

-- encode renders a value for a JSON column; nil stays NULL.
function M.encode(v: unknown): unknown
    if v == nil then return sql.NULL end
    return values.canonical(v)
end

function M.board(row: types.Row): (types.Board?, error?)
    local compiled, decode_err = M.compiled(row.compiled)
    if decode_err then return nil, decode_err end
    if not compiled then return nil, errors.new({ details = { code = "row_corrupt" }, kind = errors.INTERNAL, message = "board row has no compiled model" }) end
    local schema_version, version_err = need_int(row, "schema_version")
    if version_err or schema_version == nil then return nil, version_err end
    local layout, decode_err = stored(row.layout, nil :: types.Layout?)
    if decode_err then return nil, decode_err end

    local tombstone_floor_seq, decode_err = need_int(row, "tombstone_floor_seq")
    if decode_err or tombstone_floor_seq == nil then return nil, decode_err end

    local counter, decode_err = need_int(row, "counter")
    if decode_err or counter == nil then return nil, decode_err end

    local applied_seq, decode_err = need_int(row, "applied_seq")
    if decode_err or applied_seq == nil then return nil, decode_err end

    local digest, decode_err = need(row, "digest")
    if decode_err or digest == nil then return nil, decode_err end

    local generation, decode_err = need_int(row, "generation")
    if decode_err or generation == nil then return nil, decode_err end

    local key_prefix, decode_err = need(row, "key_prefix")
    if decode_err or key_prefix == nil then return nil, decode_err end

    local board_id, decode_err = need(row, "board_id")
    if decode_err or board_id == nil then return nil, decode_err end

    local pack_base, pack_err = stored(row.pack_base, nil :: types.JsonObject?)
    if pack_err then return nil, pack_err end
    return {
        pack = text(row.pack), pack_version = text(row.pack_version), pack_digest = text(row.pack_digest), pack_base = pack_base,
        schema_version = schema_version,
        board_id = board_id, key_prefix = key_prefix, generation = generation,
        compiled = compiled, model = schema.model(compiled), digest = digest,
        applied_seq = applied_seq, counter = counter,
        tombstone_floor_seq = tombstone_floor_seq, layout = layout,
    }, nil
end

return M
