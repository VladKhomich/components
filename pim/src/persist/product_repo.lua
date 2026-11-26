-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local bulk = require("bulk")
local codec = require("codec")
local failure = require("failure")
local json = require("json")
local narrow = require("narrow")
local persist_types = require("persist_types")
local sql = require("sql")
local types = require("types")
local values = require("values")

local M = {}

type Row = persist_types.Row

local function product_row(row: Row): (types.Product?, error?)
    local decoded, decode_err = codec.decode_row(row, { product_id = "text", sku = "text", family = "text", root_id = "text", level = "int", is_item = "int", version = "int", status = "text", state = "text", document = "json", source_seq = "json", checks = "json?" })
    if decode_err or not decoded then return nil, decode_err end
    row = decoded
    local document = row.document :: types.Document
    local source_seq = row.source_seq :: { [string]: integer }
    return {
        product_id = row.product_id :: string, sku = row.sku :: string, family = row.family :: string, parent_id = narrow.text(row.parent_id),
        root_id = row.root_id :: string, level = row.level :: integer, is_item = row.is_item :: integer, axis_key = narrow.text(row.axis_key),
        version = row.version :: integer, status = row.status :: string, state = row.state :: string, state_at = narrow.text(row.state_at),
        document = document, source_seq = source_seq, checks = row.checks :: types.CheckStamp?, check_due_seq = narrow.int(row.check_due_seq),
        created_seq = narrow.int(row.created_seq), updated_seq = narrow.int(row.updated_seq), release_id = narrow.text(row.release_id),
    }, nil
end

-- from_row parses a full kickside_pim_product row.
M.from_row = product_row

function M.get(db: persist_types.Executor, catalog_id: string, product_id: string): (types.Product?, error?)
    local rows, err = db:query("SELECT * FROM kickside_pim_product WHERE catalog_id = $1 AND product_id = $2", { catalog_id, product_id })
    if err then return nil, failure.coded(errors.wrap(err, "product read failed"), "internal") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return product_row(row)
end

function M.by_sku(db: persist_types.Executor, catalog_id: string, sku: string): (types.Product?, error?)
    local rows, err = db:query("SELECT * FROM kickside_pim_product WHERE catalog_id = $1 AND sku = $2 AND state = 'live'", { catalog_id, sku })
    if err then return nil, failure.coded(errors.wrap(err, "product read failed"), "internal") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return product_row(row)
end

-- select_in reads the products whose column is one of values, one statement
-- per chunk; extra narrows the rows further.
local function select_in(db: persist_types.Executor, catalog_id: string, column: string, values: { string }, extra: string): ({ types.Product }?, error?)
    local out: { types.Product } = {}
    local per = 10000
    for first = 1, #values, per do
        local params: persist_types.SqlParams = { catalog_id }
        local marks: { string } = {}
        for i = first, math.min(first + per - 1, #values) do
            params[#params + 1] = values[i]
            marks[#marks + 1] = "$" .. #params
        end
        local rows, err = db:query("SELECT * FROM kickside_pim_product WHERE catalog_id = $1 AND " .. column .. " IN ("
            .. table.concat(marks, ", ") .. ")" .. extra, params)
        if err then return nil, failure.coded(errors.wrap(err, "product read failed"), "internal") end
        for _, row in ipairs(rows or {}) do
            local p, derr = product_row(row)
            if derr or not p then return nil, derr end
            out[#out + 1] = p
        end
    end
    return out, nil
end

-- many reads the given products by id.
function M.many(db: persist_types.Executor, catalog_id: string, ids: { string }): ({ types.Product }?, error?)
    return select_in(db, catalog_id, "product_id", ids, "")
end

-- many_by_sku reads the live holders of the given skus.
function M.many_by_sku(db: persist_types.Executor, catalog_id: string, skus: { string }): ({ types.Product }?, error?)
    return select_in(db, catalog_id, "sku", skus, " AND state = 'live'")
end

-- load returns a product through cache, reading and caching it on a miss.
function M.load(db: persist_types.Executor, catalog_id: string, cache: { [string]: types.Product }, product_id: string): (types.Product?, error?)
    local cached = cache[product_id]
    if cached then return cached, nil end
    local p, err = M.get(db, catalog_id, product_id)
    if err or not p then return nil, err end
    cache[product_id] = p
    return p, nil
end

-- lineage maps each level on the product's path to its product, reading
-- through cache when one is given.
function M.lineage(db: persist_types.Executor, catalog_id: string, product: types.Product, cache: { [string]: types.Product }?): (types.Lineage?, error?)
    local known: { [string]: types.Product } = cache or {}
    local out: types.Lineage = { [product.level] = product }
    local at = product
    while at.parent_id do
        local parent, err = M.load(db, catalog_id, known, at.parent_id :: string)
        if err then return nil, err end
        if not parent then return nil, failure.corrupt("product lineage is broken") end
        out[parent.level] = parent
        at = parent
    end
    return out, nil
end

local function product_fields(p: types.Product): persist_types.SqlParams
    local document = next(p.document) == nil and "{}" or json.encode(p.document)
    local source_seq = next(p.source_seq) == nil and "{}" or json.encode(p.source_seq)
    return { p.sku, p.family, p.parent_id or sql.NULL, p.root_id, p.level, p.is_item, p.axis_key or sql.NULL,
        p.version, p.status, p.state, p.state_at or sql.NULL, document, source_seq, p.release_id or sql.NULL, p.created_seq, p.updated_seq,
        p.checks and values.canonical(p.checks) or sql.NULL, p.check_due_seq or sql.NULL }
end

local product_columns: { bulk.Column } = {
    { name = "catalog_id" }, { name = "product_id" }, { name = "sku" }, { name = "family" },
    { name = "parent_id" }, { name = "root_id" }, { name = "level" }, { name = "is_item" },
    { name = "axis_key" }, { name = "version" }, { name = "status" }, { name = "state" },
    { name = "state_at" }, { name = "document" }, { name = "source_seq" }, { name = "release_id" },
    { name = "created_seq" }, { name = "updated_seq" }, { name = "checks" }, { name = "check_due_seq" },
}

-- write persists independent creations or leaf edits in one batch.
-- Leaf edits preserve the product row's identity and hierarchy keys.
function M.write(db: persist_types.Executor, catalog_id: string, products: { types.Product }, insert: boolean): (boolean?, error?)
    local rows: { persist_types.SqlParams } = {}
    for _, p in ipairs(products) do
        local params: persist_types.SqlParams = { catalog_id, p.product_id }
        for _, value in ipairs(product_fields(p)) do params[#params + 1] = value end
        rows[#rows + 1] = params
    end
    local conflict = not insert and [[ ON CONFLICT (catalog_id, product_id) DO UPDATE SET
        version = excluded.version, status = excluded.status, document = excluded.document,
        source_seq = excluded.source_seq, updated_seq = excluded.updated_seq,
        checks = excluded.checks, check_due_seq = excluded.check_due_seq]] or nil
    local err = bulk.insert(db, "kickside_pim_product", product_columns, rows, conflict)
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.save(db: persist_types.Executor, catalog_id: string, p: types.Product): (boolean?, error?)
    local params = product_fields(p)
    params[#params + 1] = catalog_id
    params[#params + 1] = p.product_id
    local statement = [[UPDATE kickside_pim_product SET sku = $1, family = $2, parent_id = $3, root_id = $4, level = $5,
            is_item = $6, axis_key = $7, version = $8, status = $9, state = $10, state_at = $11, document = $12, source_seq = $13,
            release_id = $14, created_seq = $15, updated_seq = $16, checks = $17, check_due_seq = $18
            WHERE catalog_id = $19 AND product_id = $20]]
    local _, err = db:execute(statement, params)
    if err then return nil, failure.coded(errors.wrap(err, "product write failed"), "internal") end
    return true, nil
end

-- axis_slots maps each axis key under parent_id to the live child holding it.
function M.axis_slots(db: persist_types.Executor, catalog_id: string, parent_id: string): ({ [string]: string }?, error?)
    local rows, err = db:query([[SELECT product_id, axis_key FROM kickside_pim_product
        WHERE catalog_id = $1 AND parent_id = $2 AND axis_key IS NOT NULL AND state = 'live']], { catalog_id, parent_id })
    if err then return nil, failure.coded(errors.wrap(err, "axis read failed"), "internal") end
    local out: { [string]: string } = {}
    for _, row in ipairs(rows or {}) do
    local decoded, decode_err = codec.decode_row(row, { axis_key = "text", product_id = "text" })
    if decode_err or not decoded then return nil, decode_err end
    row = decoded
        out[(row.axis_key :: string)] = row.product_id :: string
    end
    return out, nil
end

function M.has_children(db: persist_types.Executor, catalog_id: string, product_id: string, pending: { [string]: types.Product }?): (boolean?, error?)
    local params: persist_types.SqlParams = { catalog_id, product_id }
    local extra = bulk.exclude_pending(params, pending, "product_id")
    local rows, err = db:query([[SELECT 1 AS present FROM kickside_pim_product
        WHERE catalog_id = $1 AND parent_id = $2 AND state = 'live']] .. extra .. " LIMIT 1", params)
    if err then return nil, failure.coded(errors.wrap(err, "children read failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

function M.count_descendants(db: persist_types.Executor, catalog_id: string, root_id: string): (integer?, error?)
    local rows, err = db:query([[SELECT COUNT(*) AS n FROM kickside_pim_product
        WHERE catalog_id = $1 AND root_id = $2 AND product_id <> $3 AND state = 'live']], { catalog_id, root_id, root_id })
    return codec.count(rows, err, "descendant count failed")
end

-- Seek on both columns of the partial index. A family-only lower bound can
-- make SQLite skip the catalog key and sort before applying LIMIT.
function M.family_occupied(db: persist_types.Executor, catalog_id: string, family: string): (boolean?, error?)
    local rows, err = db:query([[SELECT 1 FROM (
        SELECT catalog_id, family FROM kickside_pim_product
        WHERE (catalog_id, family) >= ($1, $2) AND state = 'live'
        ORDER BY catalog_id, family LIMIT 1
    ) candidate WHERE catalog_id = $1 AND family = $2]], { catalog_id, family })
    if err then return nil, failure.coded(errors.wrap(err, "family occupancy read failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

function M.populated(db: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local rows, err = db:query("SELECT 1 AS present FROM kickside_pim_product WHERE catalog_id = $1 LIMIT 1", { catalog_id })
    if err then return nil, failure.coded(errors.wrap(err, "product presence read failed"), "internal") end
    return rows ~= nil and rows[1] ~= nil, nil
end

local function descendants_column(model: types.Product): string
    return model.level == 0 and "root_id" or "parent_id"
end

function M.descendant_items(ex: persist_types.Executor, catalog_id: string, model: types.Product): ({ string }?, error?)
    local rows, err = ex:query("SELECT product_id FROM kickside_pim_product WHERE catalog_id = $1 AND "
        .. descendants_column(model) .. " = $2 AND is_item = 1", { catalog_id, model.product_id })
    if err then return nil, failure.coded(errors.wrap(err, "descendant item read failed"), "internal") end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, derr = codec.need(row, "product_id")
        if derr or not id then return nil, derr end
        ids[#ids + 1] = id
    end
    return ids, nil
end

function M.touch_descendants(tx: persist_types.Executor, catalog_id: string, model: types.Product, seq: integer): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_product SET updated_seq = $1 WHERE catalog_id = $2 AND "
        .. descendants_column(model) .. " = $3 AND product_id <> $4 AND state <> 'purged'",
        { seq, catalog_id, model.product_id, model.product_id })
    if err then return nil, failure.coded(errors.wrap(err, "descendant update failed"), "internal") end
    return true, nil
end

function M.set_checks(tx: persist_types.Executor, catalog_id: string, product_id: string, version: integer,
    generation: integer, findings: types.CheckFindings): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_pim_product SET checks = $1, check_due_seq = NULL
        WHERE catalog_id = $2 AND product_id = $3 AND version = $4]], {
        values.canonical({ generation = generation, findings = findings }), catalog_id, product_id, version })
    if err then return nil, failure.coded(errors.wrap(err, "product checks write failed"), "internal") end
    return true, nil
end

function M.mark_due(tx: persist_types.Executor, catalog_id: string, ids: { string }, seq: integer): (boolean?, error?)
    if #ids == 0 then return true, nil end
    local params: persist_types.SqlParams = { seq, catalog_id }
    local marks: { string } = {}
    for _, id in ipairs(ids) do
        params[#params + 1] = id
        marks[#marks + 1] = "$" .. #params
    end
    local _, err = tx:execute("UPDATE kickside_pim_product SET check_due_seq = $1 WHERE catalog_id = $2"
        .. " AND state = 'live' AND is_item = 1 AND product_id IN (" .. table.concat(marks, ", ") .. ")", params)
    if err then return nil, failure.coded(errors.wrap(err, "due checks write failed"), "internal") end
    return true, nil
end

type DueCursor = { seq: integer, product_id: string }
M.DueCursor = DueCursor

function M.check_due(ex: persist_types.Executor, catalog_id: string, after: DueCursor, limit: integer): ({ types.Product }?, error?)
    local rows, err = ex:query([[SELECT * FROM kickside_pim_product
        WHERE catalog_id = $1 AND check_due_seq IS NOT NULL AND (check_due_seq, product_id) > ($2, $3)
        ORDER BY check_due_seq, product_id LIMIT $4]], { catalog_id, after.seq, after.product_id, limit })
    if err then return nil, failure.coded(errors.wrap(err, "due checks read failed"), "internal") end
    local products: { types.Product } = {}
    for _, row in ipairs(rows or {}) do
        local product, decode_err = product_row(row)
        if decode_err or not product then return nil, decode_err end
        products[#products + 1] = product
    end
    return products, nil
end

function M.page_by_family(ex: persist_types.Executor, catalog_id: string, family: string, after: string,
    limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[SELECT product_id FROM kickside_pim_product
        WHERE catalog_id = $1 AND family = $2 AND state = 'live' AND is_item = 1 AND product_id > $3
        ORDER BY product_id LIMIT $4]], { catalog_id, family, after, limit })
    if err then return nil, failure.coded(errors.wrap(err, "checks rescan read failed"), "internal") end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, decode_err = codec.need(row, "product_id")
        if decode_err or not id then return nil, decode_err end
        ids[#ids + 1] = id
    end
    return ids, nil
end

function M.set_release(tx: persist_types.Executor, catalog_id: string, product_id: string, release_id: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_product SET release_id = $1 WHERE catalog_id = $2 AND product_id = $3",
        { release_id, catalog_id, product_id })
    if err then return nil, failure.coded(errors.wrap(err, "product release update failed"), "internal") end
    return true, nil
end

local function rows_of(rows: { persist_types.Row }?, err: error?, what: string): ({ persist_types.Row }?, error?)
    if err then return nil, failure.coded(errors.wrap(err, what .. " failed"), "internal") end
    return rows or {}, nil
end

-- changed pages products changed after cursor up to ceiling.
function M.changed(db: persist_types.Executor, dialect: string, catalog_id: string, ceiling: integer, cursor: types.ChangesCursor,
    families: { string }?, limit: integer): ({ persist_types.Row }?, error?)
    local params: persist_types.SqlParams = { catalog_id, ceiling, cursor.seq, cursor.product_id, limit }
    local seek = [[ FROM kickside_pim_product WHERE catalog_id = $1 AND updated_seq <= $2
        AND (updated_seq, product_id) > ($3, $4)]]
    local order = " ORDER BY updated_seq, product_id LIMIT $5"
    local statement = "SELECT *" .. seek .. order
    if families and #families > 0 then
        local wanted: { [string]: boolean } = {}
        for _, family in ipairs(families) do wanted[family] = true end
        local encoded, err = json.encode(wanted)
        if err then return nil, err end
        params[6] = encoded
        -- Seek each family's ordered keys and merge only the bounded prefixes.
        -- Read the documents by primary key after choosing the global page.
        local family_seek = [[ FROM kickside_pim_product WHERE catalog_id = $1
            AND (family, updated_seq, product_id) > (f.key, $3, $4)
            AND (family, updated_seq) <= (f.key, $2)
            ORDER BY family, updated_seq, product_id LIMIT $5]]
        local pages = "SELECT k.product_id, k.updated_seq FROM json_each($6) f CROSS JOIN "
        local products: string
        if dialect == sql.type.POSTGRES then
            pages = pages .. "LATERAL (SELECT product_id, updated_seq" .. family_seek .. ") k"
            products = [[LATERAL (SELECT * FROM kickside_pim_product
                WHERE catalog_id = $1 AND product_id = page.product_id OFFSET 0) p]]
        else
            pages = pages .. "kickside_pim_product k ON k.catalog_id = $1 AND k.product_id IN (SELECT product_id"
                .. family_seek .. ")"
            products = "kickside_pim_product p ON p.catalog_id = $1 AND p.product_id = page.product_id"
        end
        statement = "SELECT p.* FROM (" .. pages .. " ORDER BY k.updated_seq, k.product_id LIMIT $5) page"
            .. " CROSS JOIN " .. products .. " ORDER BY page.updated_seq, page.product_id"
        -- SQLite assigns named parameters by appearance. Use explicit slots.
        if dialect ~= sql.type.POSTGRES then statement = statement:gsub("%$(%d+)", "?%1") end
    end
    local rows, err = db:query(statement, params)
    return rows_of(rows, err, "changes read")
end

-- export_page pages live products by level then id, with their parent's sku.
function M.export_page(db: persist_types.Executor, catalog_id: string, after_level: integer, after_id: string, limit: integer): ({ persist_types.Row }?, error?)
    local rows, err = db:query([[SELECT p.product_id, p.sku, p.family, p.level, p.status, p.document, parent.sku AS parent_sku
        FROM kickside_pim_product p LEFT JOIN kickside_pim_product parent
          ON parent.catalog_id = p.catalog_id AND parent.product_id = p.parent_id
        WHERE p.catalog_id = $1 AND p.state = 'live' AND (p.level, p.product_id) > ($2, $3)
        ORDER BY p.level, p.product_id LIMIT $4]], { catalog_id, after_level, after_id, limit })
    return rows_of(rows, err, "export read")
end

type ReleaseProduct = { product_id: string, version: integer }

function M.release_page(ex: persist_types.Executor, catalog_id: string, model_id: string, root: boolean,
    after: string, limit: integer): ({ ReleaseProduct }?, error?)
    local column = root and "root_id" or "parent_id"
    local rows, err = ex:query("SELECT product_id, version FROM kickside_pim_product WHERE catalog_id = $1 AND " .. column
        .. " = $2 AND product_id > $3 AND is_item = 1 AND state = 'live' AND status = 'active' ORDER BY product_id LIMIT $4",
        { catalog_id, model_id, after, limit })
    if err then return nil, failure.coded(err, "internal") end
    local products: { ReleaseProduct } = {}
    for _, raw in ipairs(rows or {}) do
        local row, decode_err = codec.decode_row(raw, { product_id = "text", version = "int" })
        if decode_err or not row then return nil, decode_err end
        products[#products + 1] = { product_id = row.product_id :: string, version = row.version :: integer }
    end
    return products, nil
end

-- trashed pages expired trash in stable product order.
function M.trashed(db: persist_types.Executor, catalog_id: string, before: string, limit: integer, after: string?): ({ persist_types.Row }?, error?)
    local cursor: {at: string,id: string}={at="",id=""}
    if after and after~="" then
        local parsed,jerr=json.decode(after)
        if jerr or type(parsed)~="table" then return nil,failure.corrupt("trash retention cursor is malformed","product_after") end
        cursor=parsed :: {at:string,id:string}
    end
    local rows, err = db:query([[SELECT product_id,version,state_at FROM kickside_pim_product
        WHERE catalog_id=$1 AND state <> 'live' AND state='trashed' AND state_at < $2
        AND (state_at,product_id)>($3,$4) ORDER BY state_at,product_id LIMIT $5]],{catalog_id,before,cursor.at,cursor.id,limit})
    if err then return nil, failure.coded(errors.wrap(err, "trash scan failed"), "internal") end
    return rows or {}, nil
end

return M
