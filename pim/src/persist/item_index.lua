-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The generated item table: each live item's row, computed from its lineage.
local evaluate = require("evaluate")
local index_row = require("index_row")
local layout = require("layout")
local product_repo = require("product_repo")
local types = require("types")
local persist_types = require("persist_types")

local M = {}


-- recompute rewrites the generated rows of the given items in bulk: live items
-- get fresh rows, all others lose theirs. cache holds products the caller
-- already loaded or changed; the rest are read in bulk.
function M.recompute(tx: persist_types.Executor, dialect: string, catalog: types.CatalogState, ids: types.IdSet, cache: { [string]: types.Product }?): error?
    local compiled = catalog.compiled
    local known: { [string]: types.Product } = cache or {}
    local missing: { string } = {}
    for id in pairs(ids) do if not known[id] then missing[#missing + 1] = id end end
    local loaded, lerr = product_repo.many(tx, catalog.catalog_id, missing)
    if lerr or not loaded then return lerr end
    for _, p in ipairs(loaded) do known[p.product_id] = p end
    local rows: { persist_types.ItemRow } = {}
    local gone: { string } = {}
    local order: { string } = {}
    for id in pairs(ids) do order[#order + 1] = id end
    table.sort(order)
    for _, id in ipairs(order) do
        local item = known[id]
        if item and item.is_item == 1 and item.state == "live" then
            local path, perr = product_repo.lineage(tx, catalog.catalog_id, item, known)
            if perr or not path then return perr end
            local findings = evaluate.stored(compiled, item, catalog.generation)
            local row, rerr = index_row.row(compiled, item, path, findings)
            if rerr or not row then return rerr end
            rows[#rows + 1] = row
        else
            gone[#gone + 1] = id
        end
    end
    local function write(t: persist_types.Table): error?
        local err = layout.delete_rows(tx, dialect, t, gone)
        if not err then err = layout.write_rows(tx, dialect, t, rows, compiled.layout) end
        return err
    end
    local active, layout_err = layout.active(catalog)
    if not active then return layout_err end
    local err = write(active)
    local other = catalog.rebuild_storage and catalog.rebuild_storage.other
    if not err and other and other.retired_after == nil then
        local generated, other_err = layout.of(other.base, other.layout)
        if not generated then return other_err end
        err = write(generated)
    end
    return err
end

return M
