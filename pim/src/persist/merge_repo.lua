-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Pending term merges and their completion.
local sql = require("sql")
local narrow = require("narrow")
local values = require("values")
local codec = require("codec")
local types = require("types")
local persist_types = require("persist_types")

local failure = require("failure")

local M = {}

-- Each retired term has at most one pending merge.
function M.record(db: persist_types.Executor, m: types.Merge): (boolean?, error?)
    local _, derr = db:execute("DELETE FROM kickside_pim_merge WHERE catalog_id = $1 AND vocabulary = $2 AND from_code = $3",
        { m.catalog_id, m.vocabulary, m.from })
    if derr then return nil, failure.coded(errors.wrap(derr, "merge row replace failed"), "internal") end
    local _, err = db:execute([[INSERT INTO kickside_pim_merge (catalog_id, vocabulary, from_code, into_code, identity, source, requested_by, created_at,trace_context)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8,$9)]],
        { m.catalog_id, m.vocabulary, m.from, m.into, values.canonical(m.identity), m.source or sql.NULL, m.requested_by, m.created_at, m.trace_context and values.canonical(m.trace_context) or sql.NULL })
    if err then return nil, failure.coded(errors.wrap(err, "merge row write failed"), "internal") end
    return true, nil
end

function M.get(db: persist_types.Executor, catalog_id: string, vocabulary: string, from: string): (types.Merge?, error?)
    local rows, err = db:query("SELECT * FROM kickside_pim_merge WHERE catalog_id = $1 AND vocabulary = $2 AND from_code = $3",
        { catalog_id, vocabulary, from })
    if err then return nil, failure.coded(errors.wrap(err, "merge row read failed"), "internal") end
    local row: persist_types.Row? = rows and rows[1]
    if not row then return nil, nil end
    local decoded, derr = codec.decode_row(row, { into_code = "text", identity = "json", requested_by = "text", created_at = "text",trace_context="json?" })
    if derr or not decoded then return nil, derr end
    row = decoded
    return { catalog_id = catalog_id, vocabulary = vocabulary, from = from, into = row.into_code :: string,
        identity = row.identity :: types.JsonObject, source = narrow.text(row.source), requested_by = row.requested_by :: string,
        created_at = row.created_at :: string, trace_context=row.trace_context :: types.TraceContext? }, nil
end

function M.delete(db: persist_types.Executor, catalog_id: string, vocabulary: string, from: string): (boolean?, error?)
    local _, err = db:execute("DELETE FROM kickside_pim_merge WHERE catalog_id = $1 AND vocabulary = $2 AND from_code = $3",
        { catalog_id, vocabulary, from })
    if err then return nil, failure.coded(errors.wrap(err, "merge row delete failed"), "internal") end
    return true, nil
end


return M
