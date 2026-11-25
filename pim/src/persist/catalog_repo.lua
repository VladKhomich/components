-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local codec = require("codec")
local narrow = require("narrow")
local schema = require("schema")
local types = require("types")
local persist_types = require("persist_types")
local failure = require("failure")

local M = {}
type Row = persist_types.Row

-- get returns the catalog row with its compiled model, or
-- nil. With a dialect it locks the row (PostgreSQL FOR UPDATE; SQLite's writer lock).
function M.get(ex: persist_types.Executor, catalog_id: string, lock_dialect: string?): (types.Catalog?, error?)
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
        rebuild_job = narrow.text(row.rebuild_job), rebuild_storage = row.rebuild_storage :: types.RebuildStorage?,
        pending_columns = (row.pending_columns or {}) :: {string},
            product_count = row.product_count :: integer, item_count = row.item_count :: integer,
        trashed_count = row.trashed_count :: integer,
        tombstone_floor_seq = row.tombstone_floor_seq :: integer,
    }, nil
end

function M.schema_applying(ex: persist_types.Executor, catalog_id: string): (integer?, error?)
    local rows, err = ex:query("SELECT seq FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, nil end
    return codec.need_int(rows[1], "seq")
end

return M
