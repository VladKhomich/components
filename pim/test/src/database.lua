-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local json = require("json")
local M = {}

function M.open(): (sql.DB?, error?)
    return sql.get("app:db")
end

function M.with_db<T>(read: (sql.DB, string) -> (T?, error?)): (T?, error?)
    local db = assert(M.open())
    local result, err = read(db, db:type())
    assert(db:release())
    if err then return nil, err end
    return result, nil
end

function M.with_tx<T>(_label: string, write: (sql.Transaction, string) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db, dialect)
        local tx = assert(db:begin())
        local result, err = write(tx, dialect)
        if err then
            assert(tx:rollback())
        else
            assert(tx:commit())
        end
        return result, err
    end)
end

function M.catalog(db, id: string)
    local row = assert(db:query("SELECT * FROM kickside_pim_catalog WHERE catalog_id = $1", { id }))[1]
    if not row then return nil end
    for _, key in ipairs({ "compiled", "plugin_state", "pending_columns", "rebuild_storage" }) do
        if type(row[key]) == "string" then row[key] = assert(json.decode(row[key])) end
    end
    for _, key in ipairs({ "generation", "applied_seq", "product_count", "item_count", "trashed_count", "tombstone_floor_seq" }) do
        row[key] = assert(tonumber(row[key]))
    end
    return row
end

function M.product(db, catalog_id: string, id: string)
    local row = assert(db:query("SELECT state, version, state_at, document, checks, check_due_seq, updated_seq, release_id FROM kickside_pim_product WHERE catalog_id = $1 AND product_id = $2", { catalog_id, id }))[1]
    if not row then return nil end
    row.version = assert(tonumber(row.version))
    row.updated_seq = tonumber(row.updated_seq)
    row.check_due_seq = tonumber(row.check_due_seq)
    row.document = assert(json.decode(row.document))
    if type(row.checks) == "string" then row.checks = assert(json.decode(row.checks)) end
    return row
end

function M.retention_position(db)
    local rows = assert(db:query("SELECT * FROM kickside_pim_retention WHERE owner_id = 'pim'", {}))
    return rows[1] or { catalog_id = "", inclusive = 0, product_after = "", pending = 0, cleanup_turn = 0 }
end

function M.set_retention_position(db, position)
    return db:execute([[INSERT INTO kickside_pim_retention
        (owner_id, catalog_id, inclusive, product_after, deadline_ms, pending, cleanup_turn)
        VALUES ('pim', $1, $2, $3, $4, $5, $6)
        ON CONFLICT (owner_id) DO UPDATE SET catalog_id=$1, inclusive=$2, product_after=$3,
            deadline_ms=$4, pending=$5, cleanup_turn=$6]],
        { position.catalog_id, position.inclusive, position.product_after, position.deadline_ms or sql.NULL,
            position.pending or 0, position.cleanup_turn or 0 })
end

return M
