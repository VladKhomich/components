-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local derived = require("derived")
local document = require("document")
local driver = require("driver")
local failure = require("failure")
local fold = require("fold")
local fold_checks = require("fold_checks")
local evaluate = require("evaluate")
local narrow = require("narrow")
local persist_types = require("persist_types")
local product_repo = require("product_repo")
local release_repo = require("release_repo")
local types = require("types")

local M = {}

type IdSet = { [string]: boolean }
type Batch = {
    cache: { [string]: types.Product }, ids: IdSet, rows: integer, derived: IdSet, usage: derived.Usage,
    products: integer, items: integer, trashed: integer,
    product_writes: { [string]: types.Product }, product_inserts: boolean, checks_work: boolean,
    prefetched: { [string]: types.Product }, prefetched_through: integer,
}
M.Batch = Batch

local EV = consts.EVENTS

function M.mark(batch: Batch, product_id: string)
    if not batch.ids[product_id] then
        batch.ids[product_id] = true
        batch.rows = batch.rows + 1
    end
end

local function mark_descendants(tx: persist_types.Executor, catalog: types.Catalog, product: types.Product, batch: Batch,
    seq: integer): error?
    local catalog_id = catalog.catalog_id
    local ids, err = product_repo.descendant_items(tx, catalog_id, product)
    if err or not ids then return err end
    local checked = evaluate.has_interactive(catalog.compiled.families[product.family])
    for _, id in ipairs(ids) do
        M.mark(batch, id)
        local cached = batch.cache[id]
        if cached then
            cached.updated_seq = seq
            if checked and cached.state == "live" then cached.check_due_seq = seq end
        end
    end
    if checked and #ids > 0 then
        local _, due_err = product_repo.mark_due(tx, catalog_id, ids, seq)
        if due_err then return due_err end
        batch.checks_work = true
    end
    return nil
end

function M.flush(tx: persist_types.Executor, catalog_id: string, batch: Batch): error?
    if next(batch.product_writes) == nil then return nil end
    local rows: { types.Product } = {}
    for _, product in pairs(batch.product_writes) do rows[#rows + 1] = product end
    batch.product_writes = {}
    local _, err = product_repo.write(tx, catalog_id, rows, batch.product_inserts)
    return err
end

-- Read consecutive edits together. Structural events use the live fold cache
-- and database. A model stamp invalidates any still-unused prefetched rows.
function M.prefetch_edits(tx: persist_types.Executor, catalog_id: string, batch: Batch, events: { types.RawEvent }, first: integer,
    first_body: unknown): error?
    local ids: { string } = {}
    local seen: IdSet = {}
    batch.prefetched = {}
    for index = first, #events do
        local event = events[index]
        if event.type ~= EV.PRODUCT_CHANGED then break end
        batch.prefetched_through = index
        local body = index == first and first_body or driver.decode_body(event)
        local id = type(body) == "table" and narrow.text((body :: types.JsonObject).product_id) or nil
        if id and not batch.cache[id] and not seen[id] then
            ids[#ids + 1] = id
            seen[id] = true
        end
    end
    local products, err = product_repo.many(tx, catalog_id, ids)
    if err or not products then return err end
    for _, product in ipairs(products) do batch.prefetched[product.product_id] = product end
    return nil
end

function M.apply(tx: persist_types.Executor, catalog: types.Catalog, event: types.CreatedEvent | types.ProductEvent, batch: Batch): error?
    local body = event.body
    local catalog_id = catalog.catalog_id
    local compiled = catalog.compiled
    local seq = event.seq
    local product: types.Product?
    local _: boolean?
    local err: error?
    if event.kind == "created" then
        local created = event.body
        local root_id = created.product_id
        if body.parent_id then
            local parent, perr = product_repo.load(tx, catalog_id, batch.cache, body.parent_id :: string)
            if perr then return perr end
            if not parent then return failure.corrupt("created product names a missing parent") end
            root_id = parent.root_id
        end
        product = { product_id = created.product_id, sku = created.sku, family = created.family, parent_id = created.parent_id,
            root_id = root_id, level = created.level, is_item = created.is_item and 1 or 0, axis_key = created.axis_key,
            version = 0, status = created.status, state = "live", document = {}, source_seq = {}, created_seq = seq }
    else
        product = batch.cache[body.product_id]
        if not product and event.type == EV.PRODUCT_CHANGED then
            product = batch.prefetched[body.product_id]
            batch.prefetched[body.product_id] = nil
        end
        if not product then product, err = product_repo.load(tx, catalog_id, batch.cache, body.product_id) end
        if err then return err end
        if not product then return failure.corrupt("event names a missing product") end
    end
    local p: types.Product = product :: types.Product
    local insert = event.kind == "created"
    local buffered = p.is_item == 1 and (insert or (event.type == EV.PRODUCT_CHANGED and body.axis_key == nil))
    if not buffered or batch.product_inserts ~= insert or (insert and batch.product_writes[p.product_id]) then
        err = M.flush(tx, catalog_id, batch)
        if err then return err end
    end
    local state_before: string? = nil
    if event.kind ~= "created" then state_before = p.state end
    local before = p.state == "live" and document.usage(compiled, p.document) or {}
    document.compact(compiled, p.document)
    document.apply_patch(p.document, body.patch or {}, body.source)
    if body.status then p.status = body.status end
    if body.axis_key then p.axis_key = body.axis_key end
    if body.source and body.source_seq then p.source_seq[body.source] = math.tointeger(body.source_seq) or 0 end
    if event.type == EV.PRODUCT_MOVED then
        p.parent_id = body.parent_id
    elseif event.type == EV.PRODUCT_DELETED then
        p.state = "trashed"
        p.state_at = body.at
    elseif event.type == EV.PRODUCT_RESTORED then
        p.axis_key=body.axis_key
        p.state = "live"
        p.state_at = body.at
    elseif event.type == EV.PRODUCT_PURGED then
        p.state = "purged"
        p.state_at = body.at
        p.document = {}
    end
    p.version = p.version + 1
    p.updated_seq = seq
    batch.checks_work = fold_checks.product(catalog, p, body.checks, seq) or batch.checks_work
    if buffered then
        batch.product_inserts = insert
        batch.product_writes[p.product_id] = p
    elseif insert then
        _, err = product_repo.write(tx, catalog_id, { p }, true)
    else
        _, err = product_repo.save(tx, catalog_id, p)
    end
    if err then return err end
    batch.cache[p.product_id] = p
    batch.derived[p.product_id] = true
    local after = p.state == "live" and document.usage(compiled, p.document) or {}
    derived.usage_delta(batch.usage, before, after)
    if event.type == EV.PRODUCT_DELETED then
        _, err = release_repo.unpublish_where(tx, catalog_id, "product_id", p.product_id, nil, seq)
        if err then return err end
    end
    fold.count(batch, p, state_before, p.state)
    if p.is_item == 1 then
        M.mark(batch, p.product_id)
    elseif #(body.patch or {}) > 0 or body.status or event.type == EV.PRODUCT_MOVED then
        _, err = product_repo.touch_descendants(tx, catalog_id, p, seq)
        if err then return err end
        batch.prefetched = {}
        return mark_descendants(tx, catalog, p, batch, seq)
    end
    return nil
end

return M
