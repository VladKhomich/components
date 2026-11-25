-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local bulk = require("bulk")
local codec = require("codec")
local derived = require("derived")
local failure = require("failure")
local narrow = require("narrow")
local persist_types = require("persist_types")
local references = require("references")
local sql = require("sql")
local types = require("types")

local M = {}

type Row = persist_types.Row
type Touched = { derived: { [string]: boolean }, cache: { [string]: types.Product } }

-- flush replaces the ref and unique rows of every product the batch
-- touched with rows from its final state.
function M.flush(tx: persist_types.Executor, catalog_id: string, compiled: types.Compiled, batch: Touched): (boolean?, error?)
    local ids: { string } = {}
    for id in pairs(batch.derived) do ids[#ids + 1] = id end
    table.sort(ids)
    local scope = "catalog_id = $1"
    local removed: { [string]: boolean } = {}
    local used: { [string]: boolean } = {}
    local has_assets = compiled.has_assets == true
    if has_assets and #ids > 0 then
        local old, err = asset_repo.products(tx, catalog_id, ids)
        if err then return nil, failure.coded(err, "internal") end
        removed = old or {}
    end
    local err = bulk.delete_in(tx, "kickside_pim_ref", scope, { catalog_id }, "product_id", ids)
    if not err then err = bulk.delete_in(tx, "kickside_pim_unique_value", scope, { catalog_id }, "product_id", ids) end
    if err then return nil, failure.coded(err, "internal") end
    local ref_rows: { persist_types.SqlParams } = {}
    local unique_rows: { persist_types.SqlParams } = {}
    for _, id in ipairs(ids) do
        local product = batch.cache[id]
        if product and (product.state == "live" or (has_assets and product.state == "trashed")) then
            local refs, uniques, derr = derived.derived_rows(compiled, product)
            if derr or not refs or not uniques then return nil, derr end
            for _, r in ipairs(refs) do
                if product.state == "live" or r.kind == "asset" then
                    ref_rows[#ref_rows + 1] = { catalog_id, id, r.attribute_id, r.ctx, r.path, r.kind, r.target }
                    if r.kind == "asset" then used[r.target] = true end
                end
            end
            if product.state == "live" then
                for _, u in ipairs(uniques) do unique_rows[#unique_rows + 1] = { catalog_id, u.attribute_id, u.key, id } end
            end
        end
    end
    err = bulk.insert(tx, "kickside_pim_ref", { { name = "catalog_id" }, { name = "product_id" }, { name = "attribute_id" },
        { name = "ctx" }, { name = "path" }, { name = "kind" }, { name = "target" } }, ref_rows)
    if not err then
        err = bulk.insert(tx, "kickside_pim_unique_value", { { name = "catalog_id" }, { name = "attribute_id" }, { name = "value_key" },
            { name = "product_id" } }, unique_rows)
    end
    for id in pairs(used) do
        if removed[id] then
            removed[id] = nil
            used[id] = nil
        end
    end
    local _
    if not err and next(used) then _, err = asset_repo.protect(tx, catalog_id, used) end
    if not err and next(removed) then _, err = asset_repo.schedule(tx, catalog_id, removed) end
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

-- flush_usage applies the batch's usage deltas, one upsert per chunk.
function M.flush_usage(tx: persist_types.Executor, catalog_id: string, usage: derived.Usage): (boolean?, error?)
    local rows: { persist_types.SqlParams } = {}
    for id, delta in pairs(usage) do
        if delta.products ~= 0 or delta.key_violations ~= 0 or delta.order_violations ~= 0 then
            rows[#rows + 1] = { catalog_id, id, delta.products, delta.key_violations, delta.order_violations }
        end
    end
    local err = bulk.insert(tx, "kickside_pim_attribute_usage", { { name = "catalog_id" }, { name = "attribute_id" },
        { name = "products" }, { name = "key_violations" }, { name = "order_violations" } },
        rows, [[ ON CONFLICT (catalog_id, attribute_id) DO UPDATE SET
            products = kickside_pim_attribute_usage.products + excluded.products,
            key_violations = kickside_pim_attribute_usage.key_violations + excluded.key_violations,
            order_violations = kickside_pim_attribute_usage.order_violations + excluded.order_violations]])
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

-- unique_owner returns the product holding a unique value, if any.
function M.unique_owner(db: persist_types.Executor, catalog_id: string, attribute_id: integer, key: string): (string?, error?)
    local rows, err = db:query([[SELECT product_id FROM kickside_pim_unique_value
        WHERE catalog_id = $1 AND attribute_id = $2 AND value_key = $3]], { catalog_id, attribute_id, key })
    if err then return nil, failure.coded(errors.wrap(err, "unique value read failed"), "internal") end
    local row: Row? = rows and rows[1]
    return row and narrow.text(row.product_id) or nil, nil
end

function M.count_refs(db: persist_types.Executor, catalog_id: string, kind: string, target: string,
    pending: { [string]: types.Product }?, excluded: string?): (integer?, error?)
    local params: persist_types.SqlParams = { catalog_id, kind, target }
    local statement = "SELECT COUNT(*) AS n FROM kickside_pim_ref WHERE catalog_id = $1 AND kind = $2 AND target = $3"
    if excluded then
        params[#params + 1] = excluded
        statement = statement .. " AND product_id <> $" .. #params
    end
    local extra = bulk.exclude_pending(params, pending, "product_id")
    local rows, err = db:query(statement .. extra, params)
    return codec.count(rows, err, "reference count failed")
end

-- usage reads live product and index incompatibility counts per attribute.
function M.usage(db: persist_types.Executor, catalog_id: string): ({ [integer]: types.AttributeUsage }?, error?)
    local rows, err = db:query([[SELECT attribute_id, products, key_violations, order_violations
        FROM kickside_pim_attribute_usage WHERE catalog_id = $1 AND products > 0]], { catalog_id })
    if err then return nil, failure.coded(errors.wrap(err, "attribute usage read failed"), "internal") end
    local out: { [integer]: types.AttributeUsage } = {}
    for _, r in ipairs(rows or {}) do
        local row, decode_err = codec.decode_row(r, { attribute_id = "int", products = "int",
            key_violations = "int", order_violations = "int" })
        if decode_err or not row then return nil, decode_err end
        out[row.attribute_id :: integer] = { products = row.products :: integer,
            key_violations = row.key_violations :: integer, order_violations = row.order_violations :: integer }
    end
    return out, nil
end

local function rows_of(rows: { persist_types.Row }?, err: error?, what: string): ({ persist_types.Row }?, error?)
    if err then return nil, failure.coded(errors.wrap(err, what .. " failed"), "internal") end
    return rows or {}, nil
end

-- links pages the references to a target after a cursor.
function M.links(db: persist_types.Executor, dialect: string, catalog_id: string, kind: string, target: string, after: types.LinksCursor?, limit: integer): ({ persist_types.Row }?, error?)
    local params: persist_types.SqlParams = { catalog_id, kind, target }
    -- Keep the reference seek as the driver and resolve each SKU by primary key.
    local join = dialect == sql.type.POSTGRES
        and [[ JOIN LATERAL (SELECT sku FROM kickside_pim_product p
            WHERE p.catalog_id = r.catalog_id AND p.product_id = r.product_id AND p.state = 'live' OFFSET 0) p ON TRUE]]
        or [[ CROSS JOIN kickside_pim_product p ON p.catalog_id = r.catalog_id AND p.product_id = r.product_id AND p.state = 'live']]
    local statement = [[SELECT r.product_id, p.sku, r.attribute_id, r.ctx, r.path FROM kickside_pim_ref r]]
        .. join .. " WHERE r.catalog_id = $1 AND r.kind = $2 AND r.target = $3"
    if after then
        params = { catalog_id, kind, target, after.product_id, after.attribute_id, after.ctx, after.path }
        statement = statement .. " AND (r.product_id, r.attribute_id, r.ctx, r.path) > ($4, $5, $6, $7)"
    end
    params[#params + 1] = limit
    statement = statement .. " ORDER BY r.product_id, r.attribute_id, r.ctx, r.path LIMIT $" .. #params
    local rows, err = db:query(statement, params)
    return rows_of(rows, err, "links read")
end

local function holder_page(params: persist_types.SqlParams, limit: integer, pending: { [string]: types.Product }?): (string, string)
    -- The fold only retains references for live products.
    local extra = bulk.exclude_pending(params, pending, "product_id")
    params[#params + 1] = limit
    return [[SELECT DISTINCT product_id FROM kickside_pim_ref
        WHERE catalog_id = $1 AND kind = $2 AND target = $3]] .. extra .. " ORDER BY product_id LIMIT $" .. #params, extra
end

-- count_products counts live holders up to the caller's admission threshold.
function M.count_products(db: persist_types.Executor, catalog_id: string, kind: string, target: string, limit: integer,
    pending: { [string]: types.Product }?): (integer?, error?)
    local params: persist_types.SqlParams = { catalog_id, kind, target }
    local page = holder_page(params, limit, pending)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM (" .. page .. ") holders", params)
    return codec.count(rows, err, "reference count failed")
end

-- references lists where the first limit live products (by id) reference
-- target, every reference of each.
function M.references(db: persist_types.Executor, catalog_id: string, kind: string, target: string, limit: integer,
    pending: { [string]: types.Product }?): ({ persist_types.TermRefRow }?, error?)
    local params: persist_types.SqlParams = { catalog_id, kind, target }
    local page, extra = holder_page(params, limit, pending)
    -- The last holder bounds the second seek without splitting its references.
    local rows, err = db:query([[SELECT product_id, attribute_id, ctx, path FROM kickside_pim_ref
        WHERE catalog_id = $1 AND kind = $2 AND target = $3
        AND product_id <= (SELECT MAX(product_id) FROM (]] .. page .. ") holders)" .. extra
        .. " ORDER BY product_id", params)
    if err then return nil, failure.coded(errors.wrap(err, "reference read failed"), "internal") end
    local out: { persist_types.TermRefRow } = {}
    for _, r in ipairs(rows or {}) do
        local decoded, derr = codec.decode_row(r, { product_id = "text", attribute_id = "int", ctx = "text", path = "text" })
        if derr or not decoded then return nil, derr end
        r = decoded
        if not references.valid_path(r.path :: string) then
            return nil, failure.corrupt("PIM reference path is malformed","path")
        end
        out[#out + 1] = { product_id = (r.product_id :: string), attribute_id = (r.attribute_id :: integer),
            ctx = (r.ctx :: string), path = r.path :: string }
    end
    return out, nil
end

function M.has_term_refs(ex: persist_types.Executor, catalog_id: string, target: string): (boolean?, error?)
    local rows, err = ex:query("SELECT 1 FROM kickside_pim_ref WHERE catalog_id = $1 AND kind = 'term' AND target = $2 LIMIT 1",
        { catalog_id, target })
    if err then return nil, failure.coded(errors.wrap(err, "term reference lookup failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

return M
