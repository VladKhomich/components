-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Rebuild statements: the next page of products and the rebuild cursor.
local types = require("types")
local persist_types = require("persist_types")
local layout = require("layout")
local json = require("json")
local sql = require("sql")

local failure = require("failure")

local M = {}

-- Page across every key, including tombstones, so a run of purged keys cannot
-- turn one batch into an unbounded scan.
function M.page(tx: persist_types.Executor, catalog_id: string, after: string, limit: integer): ({ persist_types.Row }?, error?)
    local rows, err = tx:query([[SELECT * FROM kickside_pim_product WHERE catalog_id = $1 AND product_id > $2
        ORDER BY product_id LIMIT $3]], { catalog_id, after, limit })
    if err then return nil, failure.coded(errors.wrap(err, "rebuild page read failed"), "internal") end
    return rows or {}, nil
end

local function save_storage(tx: persist_types.Executor, catalog_id: string, storage: types.RebuildStorage?): error?
    local _, err = tx:execute("UPDATE kickside_pim_catalog SET rebuild_storage = $1 WHERE catalog_id = $2",
        { storage and json.encode(storage) or sql.NULL, catalog_id })
    return err and failure.coded(err, "internal") or nil
end

-- Retired storage receives no more writes. Seek past deleted keys so a batch
-- can reach its page without walking dead entries still in the index.
local function retire(tx: persist_types.Executor, dialect: string, t: persist_types.Table, after: string, limit: integer): (string?, error?)
    local rows, err = tx:query("SELECT product_id FROM " .. t.names.item .. " WHERE product_id > $1 ORDER BY product_id LIMIT $2",
        { after, limit })
    if err then return nil, failure.coded(err, "internal") end
    if not rows then return nil, failure.corrupt("rebuild page returned no result") end
    if #rows == 0 then
        local drop_err = layout.drop(tx, t.names)
        return nil, drop_err and failure.coded(drop_err, "internal") or nil
    end
    local ids: { string } = {}
    for i, row in ipairs(rows) do ids[i] = row.product_id :: string end
    local delete_err = layout.delete_rows(tx, dialect, t, ids)
    if delete_err then return nil, failure.coded(delete_err, "internal") end
    return ids[#ids], nil
end

-- Prepare the empty target before its first page. If a schema superseded a
-- target, drain that storage first so only two table sets can exist at once.
function M.prepare(tx: persist_types.Executor, dialect: string, catalog: types.CatalogState, limit: integer): (boolean?, error?)
    local storage = catalog.rebuild_storage
    if not storage then return true, nil end
    local other = storage.other
    if other and other.retired_after ~= nil then
        local generated, layout_err = layout.of(other.base, other.layout)
        if not generated then return nil, layout_err end
        local last, err = retire(tx, dialect, generated, other.retired_after, limit)
        if err then return nil, err end
        if last then
            other.retired_after = last
            local write_err = save_storage(tx, catalog.catalog_id, storage)
            if write_err then return nil, write_err end
            return false, nil
        end
        storage.other = nil
        local keep = not layout.same(storage.active, catalog.compiled.layout)
        local write_err = save_storage(tx, catalog.catalog_id, keep and storage or nil)
        if write_err then return nil, write_err end
        return false, nil
    end
    if not other and not layout.same(storage.active, catalog.compiled.layout) then
        local names, names_err = layout.names(catalog.catalog_id, catalog.generation)
        if not names then return nil, names_err end
        local desired = catalog.compiled.layout
        local err = layout.create(tx, dialect, { names = names, layout = desired })
        if err then return nil, failure.coded(err, "internal") end
        storage.other = { base = names.base, layout = desired }
        local write_err = save_storage(tx, catalog.catalog_id, storage)
        if write_err then return nil, write_err end
    end
    return true, nil
end

function M.advance(tx: persist_types.Executor, catalog_id: string, last: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_catalog SET rebuild_after = $1 WHERE catalog_id = $2", { last, catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

-- Publish the built table set and all pending indexes in the same commit.
function M.finish(tx: persist_types.Executor, catalog: types.CatalogState): error?
    local storage = catalog.rebuild_storage
    local other = storage and storage.other
    local base = catalog.item_table
    local retired: types.RebuildStorage?
    if storage and other then
        base = other.base
        retired = { active = other.layout,
            other = { base = catalog.item_table, layout = storage.active, retired_after = "" } }
    end
    local encoded = sql.NULL
    if retired then
        local value, encode_err = json.encode(retired)
        if encode_err then return failure.coded(encode_err, "internal") end
        encoded = value
    end
    local _, err = tx:execute([[UPDATE kickside_pim_catalog SET rebuild_after = NULL, rebuild_seq = NULL, pending_columns = NULL,
        item_table = $1, rebuild_storage = $2 WHERE catalog_id = $3]], { base, encoded, catalog.catalog_id })
    if err then return failure.coded(err, "internal") end
    catalog.item_table, catalog.rebuild_storage = base, retired
    catalog.rebuild_after, catalog.rebuild_seq, catalog.pending_columns = nil, nil, {}
    return nil
end

return M
