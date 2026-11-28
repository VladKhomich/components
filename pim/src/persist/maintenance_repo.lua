-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local catalog_repo = require("catalog_repo")
local failure = require("failure")
local layout = require("layout")
local codec = require("codec")
local sql = require("sql")
local time = require("time")
local clock = require("clock")
local types = require("types")
local persist_types = require("persist_types")

local M = {}


-- Purged products are permanent, nonreusable identities. Their rows remain the
-- retry addresses until the owner retires all three Core subjects outside SQL.
type Tombstone = { product_id: string, updated_seq: integer }
M.Tombstone = Tombstone
function M.tombstones(tx: persist_types.Executor, catalog_id: string, before: string, limit: integer): ({ Tombstone }?, error?)
    local rows, err = tx:query([[SELECT product_id, updated_seq FROM kickside_pim_product WHERE catalog_id = $1 AND state <> 'live' AND state = $2
        AND state_at < $3 ORDER BY state_at, product_id LIMIT $4]], { catalog_id, "purged", before, limit })
    if err then return nil, failure.coded(errors.wrap(err, "tombstone scan failed"), "internal") end
    local out: { Tombstone } = {}
    for _, raw in ipairs(rows or {}) do
        local row, derr = codec.decode_row(raw, { product_id = "text", updated_seq = "int"})
        if derr or not row then return nil, derr end
        out[#out + 1] = { product_id = row.product_id :: string, updated_seq = row.updated_seq :: integer }
    end
    return out, nil
end

-- Delete only the exact permanently purged page whose Core retirement succeeded.
function M.prune_tombstones(tx: persist_types.Executor, catalog_id: string, tombs: { Tombstone }, floor_seq: integer): (integer?, error?)
    local floor = floor_seq
    for _, row in ipairs(tombs) do
        local _, err = tx:execute("DELETE FROM kickside_pim_product WHERE catalog_id=$1 AND product_id=$2 AND state='purged' AND updated_seq=$3", { catalog_id, row.product_id, row.updated_seq })
        if err then return nil, failure.coded(errors.wrap(err, "tombstone prune failed"), "internal") end
        floor = math.max(floor, row.updated_seq)
    end
    if floor > floor_seq then
        local _, err = tx:execute("UPDATE kickside_pim_catalog SET tombstone_floor_seq=$1 WHERE catalog_id=$2", { floor, catalog_id })
        if err then return nil, failure.coded(errors.wrap(err, "tombstone floor update failed"), "internal") end
    end
    return #tombs, nil
end

function M.global_deadline(db: persist_types.Executor, pending_days: integer, creation_before: string, now: string): (integer?, error?)
    local earliest:integer? = nil
    for _, class in ipairs({ { name = "kickside_pim_creation", column = "reserved_at", days = pending_days, before = creation_before },
        { name = "kickside_pim_receipt", column = "expires_at", days = 0, before = now }}) do
        local rows, err = db:query("SELECT " .. class.column .. " AS at FROM " .. class.name .. " WHERE " .. class.column .. ">=$1 ORDER BY " .. class.column .. " LIMIT 1", { class.before })
        if err then return nil, failure.coded(err, "internal") end
        if rows and rows[1] then
            local instant, perr = time.parse(time.RFC3339, rows[1].at :: string)
            if perr or not instant then return nil, perr and failure.coded(perr, "internal") or nil end
            local deadline = math.floor(instant:unix_nano()/1000000)+class.days*86400000 + 1000
            earliest = earliest and math.min(earliest, deadline) or deadline
        end
    end
    return earliest, nil
end

type Position = { catalog_id: string, inclusive: integer, product_after: string, deadline_ms: integer?, pending: integer?, cleanup_turn: integer? }
M.Position = Position

function M.position(db: persist_types.Executor): (Position?, error?)
    local rows, err = db:query("SELECT catalog_id, inclusive, product_after, deadline_ms, pending, cleanup_turn FROM kickside_pim_retention WHERE owner_id = 'pim'", {})
    if err then return nil, failure.coded(err, "retention_position_read") end
    if not rows or not rows[1] then
        return { catalog_id = "", inclusive = 0, product_after = "", pending = 0, cleanup_turn = 0 }, nil
    end
    local row, derr = codec.decode_row(rows[1], { catalog_id = "text", inclusive = "int", product_after = "text", cleanup_turn = "int" })
    if derr or not row then return nil, derr end
    return { catalog_id = row.catalog_id :: string, inclusive = row.inclusive :: integer, product_after = row.product_after :: string,
        deadline_ms = tonumber(row.deadline_ms) :: integer?, pending = tonumber(row.pending) :: integer?, cleanup_turn = row.cleanup_turn :: integer }, nil
end

function M.advance(db: persist_types.Executor, position: Position): (boolean?, error?)
    local _, err = db:execute([[INSERT INTO kickside_pim_retention (owner_id, catalog_id, inclusive, product_after,
        deadline_ms, pending, cleanup_turn) VALUES ('pim', $1, $2, $3, $4, $5, $6)
        ON CONFLICT (owner_id) DO UPDATE SET catalog_id = excluded.catalog_id, inclusive = excluded.inclusive,
            product_after = excluded.product_after, deadline_ms = excluded.deadline_ms, pending = excluded.pending,
            cleanup_turn = excluded.cleanup_turn
        WHERE kickside_pim_retention.catalog_id <> excluded.catalog_id
            OR kickside_pim_retention.inclusive <> excluded.inclusive
            OR kickside_pim_retention.product_after <> excluded.product_after
            OR kickside_pim_retention.deadline_ms IS DISTINCT FROM excluded.deadline_ms
            OR kickside_pim_retention.pending <> excluded.pending
            OR kickside_pim_retention.cleanup_turn <> excluded.cleanup_turn]],
        { position.catalog_id, position.inclusive, position.product_after, position.deadline_ms or sql.NULL, position.pending or 0, position.cleanup_turn or 0 })
    if err then return nil, failure.coded(err, "retention_position_write") end
    return true, nil
end

local CATALOGS_POSTGRES = [[SELECT page.catalog_id, page.compiled, page.retention_after,
        COALESCE((SELECT 1 FROM kickside_pim_cleanup AS q WHERE q.catalog_id = page.catalog_id), 0) AS teardown
        FROM (SELECT catalog_id, compiled, retention_after FROM kickside_pim_catalog
            WHERE catalog_id COLLATE "C" >= $1 AND (catalog_id COLLATE "C" > $1 OR $2 = 1)
            ORDER BY catalog_id COLLATE "C" LIMIT $3) AS page ORDER BY page.catalog_id COLLATE "C"]]
local CATALOGS_SQLITE = CATALOGS_POSTGRES:gsub(' COLLATE "C"', '')

-- Take the key page before probing teardown so queued keys can advance the sweep.
function M.catalogs(db: persist_types.Executor, dialect: string?, position: Position, limit: integer): ({ persist_types.Row }?, error?)
    local statement = dialect == sql.type.POSTGRES and CATALOGS_POSTGRES or CATALOGS_SQLITE
    local rows, err = db:query(statement, { position.catalog_id, position.inclusive, limit })
    if err then return nil, failure.coded(errors.wrap(err, "catalog scan failed"), "internal") end
    return rows or {}, nil
end

function M.plugin_catalogs(ex: persist_types.Executor, after: string, limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[SELECT catalog_id FROM kickside_pim_catalog
        WHERE catalog_id > $1 AND plugin_state NOT IN ('{}', '[]') ORDER BY catalog_id LIMIT $2]], { after, limit })
    if err then return nil, failure.coded(err, "plugin_catalog_page_failed") end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do ids[#ids + 1] = row.catalog_id :: string end
    return ids, nil
end

type Cleanup = { catalog_id: string, cleaned: integer }
M.Cleanup = Cleanup

function M.enqueue_cleanup(tx: persist_types.Executor, catalog_id: string, cleaned: boolean): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_cleanup (catalog_id, cleaned) VALUES ($1, $2)
        ON CONFLICT (catalog_id) DO UPDATE SET cleaned = excluded.cleaned]], { catalog_id, cleaned and 1 or 0 })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.cleanup_page(db: persist_types.Executor, limit: integer): ({ Cleanup }?, error?)
    local rows, err = db:query("SELECT catalog_id,cleaned FROM kickside_pim_cleanup ORDER BY attempted_at,catalog_id LIMIT $1", { limit })
    if err then return nil, failure.coded(err, "internal") end
    local out:{ Cleanup } = {}
    for _, raw in ipairs(rows or {}) do
        local row, derr = codec.decode_row(raw, { catalog_id = "text", cleaned = "int"})
        if derr or not row then return nil, derr end
        out[#out + 1] = { catalog_id = row.catalog_id :: string, cleaned = row.cleaned :: integer }
    end
    return out, nil
end

function M.attempt_cleanup(tx: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_cleanup SET attempted_at=$1 WHERE catalog_id=$2", { clock.deadline(0).at, catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.finish_cleanup(tx: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_pim_cleanup WHERE catalog_id = $1", { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

-- The strict age comparison makes a row eligible in the next timestamp second.
function M.deadline(db: persist_types.Executor, catalog_id: string, effective: types.Policy,
    cutoffs: { [string]: string }): (integer?, error?)
    local earliest: integer? = nil
    local classes = {
        { table = "kickside_pim_import_work", column = "completed_at", days = effective.import_days, before = cutoffs.import_work },
        { table = "kickside_pim_proposal", column = "created_at", days = effective.proposal_days, before = cutoffs.proposal },
        { table = "kickside_pim_release_job", column = "completed_at", days = effective.completed_work_days, before = cutoffs.release_job, filter = " AND done=1" },
        { table = "kickside_pim_release_job", column = "created_at", days = effective.abandoned_work_days, before = cutoffs.release_abandoned, filter = " AND done=0" },
        { table = "kickside_pim_product", column = "state_at", state = "trashed", days = effective.trash_days, before = cutoffs.trash },
        { table = "kickside_pim_product", column = "state_at", state = "purged", days = effective.tombstone_days, before = cutoffs.tombstone },
        { table = "kickside_pim_change", column = "at", days = effective.audit_days, before = cutoffs.audit },
        { table = "kickside_pim_release", column = "created_at", days = effective.audit_days, before = cutoffs.audit },
        { table = "kickside_pim_generation", column = "applied_at", days = effective.audit_days, before = cutoffs.audit },
        { table = "kickside_pim_term", column = "retired_at", days = effective.audit_days, before = cutoffs.audit, filter = " AND retired=1" },
        { table = "kickside_pim_publication", column = "updated_at", days = effective.audit_days, before = cutoffs.audit, filter = " AND state<>'published'" },
    }
    for _, class in ipairs(classes) do
        if class.days > 0 then
            local filter = class.state and " AND state <> 'live' AND state=$3" or class.filter or ""
            if class.table == "kickside_pim_import_work" then filter = filter .. " AND done=1" end
            local rows, err = db:query("SELECT " .. class.column .. " AS at FROM " .. class.table ..
                " WHERE catalog_id=$1 AND " .. class.column .. ">=$2" .. filter .. " ORDER BY " .. class.column .. " LIMIT 1",
                class.state and { catalog_id, class.before, class.state } or { catalog_id, class.before })
            if err then return nil, failure.coded(errors.wrap(err, "retention deadline read"), "internal") end
            local at = rows[1] and rows[1].at
            if at ~= nil and at ~= sql.NULL then
                local instant, perr = time.parse(time.RFC3339, at :: string)
                if perr then return nil, failure.coded(errors.wrap(perr, "retention timestamp"), "internal") end
                local deadline = math.floor(instant:unix_nano() / 1000000) + class.days * 86400000 + 1000
                earliest = earliest and math.min(earliest, deadline) or deadline
            end
        end
    end
    return earliest, nil
end

function M.cleanup_pending(ex: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local rows, err = ex:query("SELECT 1 FROM kickside_pim_cleanup WHERE catalog_id = $1", { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

type Key = string|integer
type Cursor = { at:string, keys:{ Key }}
M.Cursor = Cursor
local ARCHIVE_CLASSES:{ [string]:{ table:string, at:string, keys:{ string }, filter:string }} = {
    release = { table = "kickside_pim_release", at = "created_at", keys = {"release_id"}, filter = ""},
    generation = { table = "kickside_pim_generation", at = "applied_at", keys = {"generation"}, filter = ""},
    term = { table = "kickside_pim_term", at = "retired_at", keys = {"vocabulary","code"}, filter = " AND retired=1"},
}
local function exists(tx:persist_types.Executor, statement:string, params:persist_types.SqlParams): (boolean?, error?)
    local rows, err = tx:query(statement .. " LIMIT 1", params)
    if err then return nil, err end
    return rows ~= nil and #rows > 0, nil
end
local function protected(tx:persist_types.Executor, catalog:types.CatalogState, name:string, row:persist_types.Row, defaults:{ [string]:boolean }): (boolean?, error?)
    local id = catalog.catalog_id
    if name == "release" then
        return exists(tx,"SELECT 1 FROM kickside_pim_publication WHERE catalog_id=$1 AND release_id=$2 AND state='published'", { id, row.release_id })
    elseif name == "generation" then
        if tonumber(row.generation) == catalog.generation or catalog.rebuild_after then return true, nil end
        local pending, err = exists(tx,"SELECT 1 FROM kickside_pim_schema_work WHERE catalog_id=$1", { id })
        if err or pending then return pending, err end
        return exists(tx,"SELECT 1 FROM kickside_pim_release WHERE catalog_id=$1 AND generation=$2", { id, row.generation })
    end
    local vocabulary, code = row.vocabulary :: string, row.code :: string
    if defaults[vocabulary .. ":" .. code] then return true, nil end
    local parent, perr = exists(tx,"SELECT 1 FROM kickside_pim_term WHERE catalog_id=$1 AND vocabulary=$2 AND parent=$3", { id, vocabulary, code })
    if perr or parent then return parent, perr end
    local used, uerr = exists(tx,"SELECT 1 FROM kickside_pim_ref WHERE catalog_id=$1 AND kind='term' AND target=$2", { id, vocabulary .. ":" .. code })
    if uerr or used then return used, uerr end
    local merging, merr = exists(tx,"SELECT 1 FROM kickside_pim_merge WHERE catalog_id=$1 AND vocabulary=$2 AND from_code=$3", { id, vocabulary, code })
    if merr or merging then return merging, merr end
    return exists(tx,"SELECT 1 FROM kickside_pim_merge WHERE catalog_id=$1 AND vocabulary=$2 AND into_code=$3", { id, vocabulary, code })
end
type ArchivePage = { removed: integer, spent: integer, cursor: Cursor? }

function M.archive_page(tx:persist_types.Executor, catalog:types.CatalogState, name:string, before:string, limit:integer, cursor:Cursor?, defaults:{ [string]:boolean }): (ArchivePage?, error?)
    if limit == 0 then return { removed = 0, spent = 0, cursor = cursor }, nil end
    local class = ARCHIVE_CLASSES[name]
    local cols = { class.at }
    for _, key in ipairs(class.keys) do cols[#cols + 1] = key end
    local params:persist_types.SqlParams = { catalog.catalog_id, before }
    local condition = "catalog_id=$1 AND " .. class.at .. "<$2" .. class.filter
    if cursor then
        params[#params + 1] = cursor.at
        local marks = {"$3"}
        for _, key in ipairs(cursor.keys) do params[#params + 1] = key; marks[#marks + 1] = "$" .. #params end
        condition = condition .. " AND (" .. table.concat(cols,",") .. ")>(" .. table.concat(marks,",") .. ")"
    end
    params[#params + 1] = limit
    local rows, err = tx:query("SELECT " .. table.concat(cols,",") .. " FROM " .. class.table .. " WHERE " .. condition .. " ORDER BY " .. table.concat(cols,",") .. " LIMIT $" .. #params, params)
    if err then return nil, failure.coded(err, "internal") end
    local removed = 0
    local last:Cursor? = nil
    for _, row in ipairs(rows or {}) do
        local keys:{ Key } = {}
        for _, key in ipairs(class.keys) do keys[#keys + 1] = row[key] :: Key end
        last = { at = row[class.at] :: string, keys = keys }
        local keep, kerr = protected(tx, catalog, name, row, defaults)
        if kerr then return nil, failure.coded(kerr, "internal") end
        if not keep then
            if name == "release" then
                local _, pin_err = asset_repo.unpin_release(tx, catalog.catalog_id, row.release_id :: string)
                if pin_err then return nil, pin_err end
                local _, uerr = tx:execute("UPDATE kickside_pim_product SET release_id=NULL WHERE catalog_id=$1 AND release_id=$2", { catalog.catalog_id, row.release_id })
                if uerr then return nil, failure.coded(uerr, "internal") end
            end
            local bound:persist_types.SqlParams = { catalog.catalog_id }
            local where = "catalog_id=$1"
            for _, key in ipairs(class.keys) do bound[#bound + 1] = row[key]; where = where .. " AND " .. key .. "=$" .. #bound end
            local _, derr = tx:execute("DELETE FROM " .. class.table .. " WHERE " .. where, bound)
            if derr then return nil, failure.coded(derr, "internal") end
            removed = removed + 1
        end
    end
    local spent = #(rows or {})
    return { removed = removed, spent = spent, cursor = spent == limit and last or nil }, nil
end

type Table = { name: string, keys: string }
local TABLES: { Table } = {
    { name = "kickside_pim_import_map", keys = "old_id"},
    { name = "kickside_pim_import_work", keys = "catalog_id"},
    { name = "kickside_pim_receipt", keys = "marker"},
    { name = "kickside_pim_creation", keys = "component_id"},
    { name = "kickside_pim_schema_work", keys = "seq" },
    { name = "kickside_pim_release_job", keys = "request_id" },
    { name = "kickside_pim_change", keys = "seq, n" },
    { name = "kickside_pim_proposal", keys = "proposal_id" },
    { name = "kickside_pim_publication", keys = "channel, product_id" },
    { name = "kickside_pim_publication_floor", keys = "channel" },
    { name = "kickside_pim_release", keys = "release_id" },
    { name = "kickside_pim_attribute_usage", keys = "attribute_id" },
    { name = "kickside_pim_unique_value", keys = "attribute_id, value_key" },
    { name = "kickside_pim_ref", keys = "product_id, attribute_id, ctx, path" },
    { name = "kickside_pim_product", keys = "product_id" },
    { name = "kickside_pim_term", keys = "vocabulary, code" },
    { name = "kickside_pim_generation", keys = "generation" },
    { name = "kickside_pim_merge", keys = "vocabulary, from_code" },
}

type DeletePage = { removed: integer, more: boolean }

-- Delete a bounded page and report whether it fills the quota.
local function delete_page(tx: persist_types.Executor, name: string, keys: string, where: string, params: persist_types.SqlParams, limit: integer): (DeletePage?, error?)
    local bound: persist_types.SqlParams = {}
    for i, value in ipairs(params) do bound[i] = value end
    bound[#bound + 1] = math.max(1, limit)
    local selection = "SELECT " .. keys .. " FROM " .. name .. " WHERE " .. where .. " ORDER BY " .. keys .. " LIMIT $" .. #bound
    local rows, err = tx:query(selection, bound)
    if err then return nil, failure.coded(errors.wrap(err, "cleanup page scan " .. name), "internal") end
    local n = #(rows or {})
    if limit == 0 then return { removed = 0, more = n > 0 }, nil end
    if n > 0 then
        local _, derr = tx:execute("DELETE FROM " .. name .. " WHERE " .. where .. " AND (" .. keys .. ") IN (" .. selection .. ")", bound)
        if derr then return nil, failure.coded(errors.wrap(derr, "cleanup page delete " .. name), "internal") end
    end
    return { removed = n, more = n == limit }, nil
end

local RETENTION_CLASSES: { [string]: { table: string, keys: string, where: string } } = {
    release_job = { table = "kickside_pim_release_job", keys = "completed_at, request_id", where = "done = 1 AND completed_at < $2" },
    release_abandoned = { table = "kickside_pim_release_job", keys = "created_at, request_id", where = "done = 0 AND created_at < $2" },
    proposal = { table = "kickside_pim_proposal", keys = "created_at, proposal_id", where = "created_at < $2" },
    import_map = { table = "kickside_pim_import_map", keys = "old_id",
        where = "EXISTS (SELECT 1 FROM kickside_pim_import_work w WHERE w.catalog_id = $1 AND w.done = 1 AND w.completed_at < $2)" },
    import_work = { table = "kickside_pim_import_work", keys = "catalog_id",
        where = "done = 1 AND completed_at < $2 AND NOT EXISTS (SELECT 1 FROM kickside_pim_import_map m WHERE m.catalog_id = $1)" },
    usage = { table = "kickside_pim_attribute_usage", keys = "attribute_id", where = "products = 0" },
}

function M.prune_class(tx: persist_types.Executor, catalog_id: string, name: string, cutoff: string?, quota: integer): (DeletePage?, error?)
    local class = RETENTION_CLASSES[name]
    if not class then return nil, failure.corrupt("unknown retention class", name) end
    local params: persist_types.SqlParams = { catalog_id }
    if cutoff then params[2] = cutoff end
    return delete_page(tx, class.table, class.keys, "catalog_id = $1 AND " .. class.where, params, quota)
end

local SCHEMA_CLASSES: { [string]: { table: string, keys: string, column: string } } = {
    ref = { table = "kickside_pim_ref", keys = "product_id, attribute_id, ctx, path", column = "attribute_id" },
    unique_value = { table = "kickside_pim_unique_value", keys = "attribute_id, value_key", column = "attribute_id" },
    usage = { table = "kickside_pim_attribute_usage", keys = "attribute_id", column = "attribute_id" },
    term = { table = "kickside_pim_term", keys = "vocabulary, code", column = "vocabulary" },
    merge = { table = "kickside_pim_merge", keys = "vocabulary, from_code", column = "vocabulary" },
}

function M.prune_schema(tx: persist_types.Executor, catalog_id: string, name: string, key: string | integer, quota: integer): (DeletePage?, error?)
    local class = SCHEMA_CLASSES[name]
    if not class then return nil, failure.corrupt("unknown schema cleanup class", name) end
    return delete_page(tx, class.table, class.keys, "catalog_id = $1 AND " .. class.column .. " = $2", { catalog_id, key }, quota)
end

type TeardownPage = { done: boolean, removed: integer }

local function generated_page(tx: persist_types.Executor, dialect: string, t: persist_types.Table, limit: integer): (TeardownPage?, error?)
    local names = t.names
    local remaining = limit
    local generated: { Table } = { { name = names.set, keys = "product_id, col, value_key" }, { name = names.item, keys = "product_id" } }
    if dialect ~= sql.type.POSTGRES and #t.layout.search > 0 then
        generated[#generated + 1] = { name = names.fts, keys = "rowid" }
    end
    for _, table in ipairs(generated) do
        local page, err = delete_page(tx, table.name, table.keys, "1 = 1", {}, remaining)
        if err or not page then return nil, err end
        remaining = remaining - page.removed
        if page.more then return { done = false, removed = limit - remaining }, nil end
    end
    return { done = true, removed = limit - remaining }, nil
end

function M.teardown_page(tx: persist_types.Executor, dialect: string, catalog_id: string, limit: integer): (TeardownPage?, error?)
    local current, cerr = catalog_repo.get(tx, catalog_id, dialect)
    if cerr then return nil, cerr end
    local owned, asset_err = asset_repo.collectable(tx, catalog_id, 1, true)
    if asset_err then return nil, asset_err end
    if owned and #owned > 0 then return { done = false, removed = 0 }, nil end
    local remaining = limit
    if current then
        local generated = { layout.active(current) }
        local other = current.rebuild_storage and current.rebuild_storage.other
        if other then generated[#generated + 1] = layout.of(other.base, other.layout) end
        for _, t in ipairs(generated) do
            local page, err = generated_page(tx, dialect, t, remaining)
            if err or not page then return nil, err end
            remaining = remaining - page.removed
            if not page.done then return { done = false, removed = limit - remaining }, nil end
        end
    end
    for _, t in ipairs(TABLES) do
        local page, err = delete_page(tx, t.name, t.keys, "catalog_id = $1", { catalog_id }, remaining)
        if err or not page then return nil, err end
        remaining = remaining - page.removed
        if page.more then return { done = false, removed = limit - remaining }, nil end
    end
    if current then
        if remaining == 0 then return { done = false, removed = limit - remaining }, nil end
        local derr = layout.drop(tx, layout.from_base(current.item_table))
        if derr then return nil, derr end
        local other = current.rebuild_storage and current.rebuild_storage.other
        if other then
            local oerr = layout.drop(tx, layout.from_base(other.base))
            if oerr then return nil, oerr end
        end
        local _, err = tx:execute("DELETE FROM kickside_pim_catalog WHERE catalog_id = $1", { catalog_id })
        if err then return nil, failure.coded(err, "internal") end
    end
    return { done = true, removed = limit - remaining + (current and 1 or 0) }, nil
end
return M
