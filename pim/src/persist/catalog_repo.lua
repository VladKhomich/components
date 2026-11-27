-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local json = require("json")
local codec = require("codec")
local narrow = require("narrow")
local schema = require("schema")
local types = require("types")
local persist_types = require("persist_types")
local failure = require("failure")
local values = require("values")

local M = {}
type Row = persist_types.Row

-- get returns the catalog row with its compiled model, or
-- nil. With a dialect it locks the row (PostgreSQL FOR UPDATE; SQLite's writer lock).
function M.get(ex: persist_types.Executor, catalog_id: string, lock_dialect: string?): (types.CatalogState?, error?)
    local suffix = ""
    if lock_dialect == sql.type.POSTGRES then suffix = " FOR UPDATE" end
    local rows, err = ex:query("SELECT * FROM kickside_pim_catalog WHERE catalog_id = $1" .. suffix, { catalog_id })
    if err then return nil, failure.coded(errors.wrap(err, "catalog read failed"), "internal") end
    local row: Row? = rows and rows[1]
    if not row then return nil, nil end
    local decoded, decode_err = codec.decode_row(row, { catalog_id = "text", generation = "int", applied_seq = "int", item_table = "text", digest = "text", layout_digest = "text", product_count = "int", item_count = "int", trashed_count = "int", tombstone_floor_seq = "int", compiled = "json", plugin_state = "json", pending_columns = "json?", rebuild_storage = "json?" })
    if decode_err or not decoded then return nil, decode_err end
    row = decoded
    local compiled = row.compiled :: types.Compiled
    return {
        plugin_after = row.plugin_after :: string?, plugin_state = row.plugin_state :: { [string]: types.PluginIntent }, catalog_id = row.catalog_id :: string, generation = row.generation :: integer, applied_seq = row.applied_seq :: integer,
        compiled = schema.with_index(compiled), item_table = row.item_table :: string, digest = row.digest :: string,
        layout_digest = row.layout_digest :: string, rebuild_after = narrow.text(row.rebuild_after), rebuild_seq = narrow.int(row.rebuild_seq),
        checks_rescan_after = narrow.text(row.checks_rescan_after),
        rebuild_job = narrow.text(row.rebuild_job), rebuild_storage = row.rebuild_storage :: types.RebuildStorage?,
        pending_columns = (row.pending_columns or {}) :: {string},
            product_count = row.product_count :: integer, item_count = row.item_count :: integer,
        trashed_count = row.trashed_count :: integer,
        tombstone_floor_seq = row.tombstone_floor_seq :: integer,
    }, nil
end

function M.committed(ex: persist_types.Executor, ids: { string }): ({ [string]: persist_types.Row }?, error?)
    if #ids == 0 then return {}, nil end
    local params: { string } = {}
    for i = 1, #ids do params[i] = "$" .. tostring(i) end
    local rows, err = ex:query("SELECT catalog_id, generation, product_count, item_count, rebuild_after, applied_seq"
        .. " FROM kickside_pim_catalog WHERE catalog_id IN (" .. table.concat(params, ",") .. ")", ids)
    if err then return nil, failure.coded(errors.wrap(err, "catalog discovery failed"), "internal") end
    local by_id: { [string]: persist_types.Row } = {}
    for _, row in ipairs(rows or {}) do
        local decoded, derr = codec.decode_row(row, { catalog_id = "text", generation = "int",
            product_count = "int", item_count = "int", applied_seq = "int" })
        if derr or not decoded then return nil, derr end
        by_id[decoded.catalog_id :: string] = decoded
    end
    return by_id, nil
end

function M.schema_applying(ex: persist_types.Executor, catalog_id: string): (integer?, error?)
    local rows, err = ex:query("SELECT seq FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, nil end
    return codec.need_int(rows[1], "seq")
end

function M.exists(ex: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local rows, err = ex:query("SELECT 1 FROM kickside_pim_catalog WHERE catalog_id = $1", { catalog_id })
    if err then return nil, failure.coded(errors.wrap(err, "catalog presence read failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

local function write(tx: persist_types.Executor, statement: string, params: persist_types.SqlParams, context: string): (boolean?, error?)
    local _, err = tx:execute(statement, params)
    if err then return nil, failure.coded(errors.wrap(err, context), "internal") end
    return true, nil
end

type GenerationUpdate = {
    generation: integer, compiled: string, digest: string, layout_digest: string, at: string,
}
type CatalogInsert = GenerationUpdate & { catalog_id: string, item_table: string, seq: integer }

function M.insert(tx: persist_types.Executor, row: CatalogInsert): (boolean?, error?)
    return write(tx, [[INSERT INTO kickside_pim_catalog (catalog_id, generation, compiled, digest, layout_digest, item_table,
        applied_seq, product_count, item_count, trashed_count, tombstone_floor_seq, created_at, updated_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7, 0, 0, 0, 0, $8, $9)]],
        { row.catalog_id, row.generation, row.compiled, row.digest, row.layout_digest, row.item_table, row.seq, row.at, row.at },
        "catalog insert failed")
end

function M.update_generation(tx: persist_types.Executor, catalog_id: string, row: GenerationUpdate,
    storage: types.RebuildStorage?): (boolean?, error?)
    return write(tx, [[UPDATE kickside_pim_catalog SET generation = $1, compiled = $2, digest = $3, layout_digest = $4,
        rebuild_storage = $5, updated_at = $6 WHERE catalog_id = $7]],
        { row.generation, row.compiled, row.digest, row.layout_digest, storage and json.encode(storage) or sql.NULL, row.at, catalog_id },
        "catalog generation update failed")
end

type GenerationRow = {
    catalog_id: string, generation: integer, declaration: types.Declaration, compiled: string,
    digest: string, class: string, actor: string, seq: integer, at: string,
}

function M.insert_generation(tx: persist_types.Executor, row: GenerationRow): (boolean?, error?)
    return write(tx, [[INSERT INTO kickside_pim_generation (catalog_id, generation, declaration, compiled, digest, class, actor, applied_seq,
        applied_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)]],
        { row.catalog_id, row.generation, json.encode(row.declaration), row.compiled, row.digest, row.class, row.actor, row.seq, row.at },
        "generation insert failed")
end

function M.set_plugin_state(tx: persist_types.Executor, catalog_id: string,
    state: { [string]: types.PluginIntent }): (boolean?, error?)
    return write(tx, "UPDATE kickside_pim_catalog SET plugin_state = $1 WHERE catalog_id = $2",
        { values.canonical(state), catalog_id }, "plugin state write failed")
end

function M.set_checks_rescan(tx: persist_types.Executor, catalog_id: string, after: string?): (boolean?, error?)
    return write(tx, "UPDATE kickside_pim_catalog SET checks_rescan_after = $1 WHERE catalog_id = $2",
        { after or sql.NULL, catalog_id }, "checks rescan cursor write failed")
end

function M.set_plugin_after(tx: persist_types.Executor, catalog_id: string, after: string): (boolean?, error?)
    return write(tx, "UPDATE kickside_pim_catalog SET plugin_after = $1 WHERE catalog_id = $2 AND plugin_after <> $1",
        { after, catalog_id }, "plugin cursor write failed")
end

function M.set_retention_cursor(tx: persist_types.Executor, catalog_id: string, encoded: string): (boolean?, error?)
    return write(tx, "UPDATE kickside_pim_catalog SET retention_after = $1 WHERE catalog_id = $2 AND retention_after <> $1",
        { encoded, catalog_id }, "retention cursor write failed")
end

function M.schedule_rebuild(tx: persist_types.Executor, catalog_id: string, seq: integer, job_id: string,
    pending: { string }): (boolean?, error?)
    return write(tx, [[UPDATE kickside_pim_catalog SET rebuild_after = '', rebuild_seq = $1, rebuild_job = $2,
        pending_columns = $3 WHERE catalog_id = $4]], { seq, job_id, values.canonical(pending), catalog_id },
        "rebuild schedule write failed")
end

type Counters = { products: integer, items: integer, trashed: integer }

function M.advance_applied(tx: persist_types.Executor, catalog_id: string, seq: integer, delta: Counters): (boolean?, error?)
    return write(tx, [[UPDATE kickside_pim_catalog SET applied_seq = $1, product_count = product_count + $2,
        item_count = item_count + $3, trashed_count = trashed_count + $4 WHERE catalog_id = $5]],
        { seq, delta.products, delta.items, delta.trashed, catalog_id }, "catalog progress write failed")
end

function M.schema_work_pending(tx: persist_types.Executor, catalog_id: string, seq: integer): (boolean?, error?)
    return write(tx, [[INSERT INTO kickside_pim_schema_work (catalog_id, seq) VALUES ($1, $2)
        ON CONFLICT (catalog_id) DO UPDATE SET seq = excluded.seq]], { catalog_id, seq }, "schema work write failed")
end

function M.schema_work_done(tx: persist_types.Executor, catalog_id: string): (boolean?, error?)
    return write(tx, "DELETE FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog_id }, "schema work delete failed")
end

-- Generation is one applied schema: its effective declaration and compiled model.
type Generation = { declaration: types.Declaration, compiled: types.Compiled }

-- generation returns the declaration and compiled model of one generation.
function M.generation(db: persist_types.Executor, catalog_id: string, generation: integer): (Generation?, error?)
    local rows, err = db:query("SELECT declaration, compiled FROM kickside_pim_generation WHERE catalog_id = $1 AND generation = $2",
        { catalog_id, generation })
    if err then return nil, failure.coded(errors.wrap(err, "generation read failed"), "internal") end
    local row: Row? = rows and rows[1]
    if not row then return nil, nil end
    local decoded, decode_err = codec.decode_row(row, { declaration = "json", compiled = "json" })
    if decode_err or not decoded then return nil, decode_err end
    row = decoded
    local declaration = row.declaration :: types.Declaration
    local compiled = row.compiled :: types.Compiled
    return { declaration = declaration, compiled = schema.with_index(compiled) }, nil
end

-- declaration returns the effective declaration of the catalog's active generation.
function M.declaration(db: persist_types.Executor, catalog_id: string, generation: integer): (types.Declaration?, error?)
    local g, err = M.generation(db, catalog_id, generation)
    if err or not g then return nil, err end
    return g.declaration, nil
end

return M
