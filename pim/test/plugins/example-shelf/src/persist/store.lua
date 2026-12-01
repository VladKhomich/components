-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local types = require("types")
local error_envelope = require("error_envelope")
local M = {}

type DB = sql.DB
type Executor = DB | sql.Transaction
M.DB = DB

function M.with_db<T>(run: (sql.DB) -> (T?, error?)): (T?, error?)
    local config, config_err = registry.get("example.shelf.persist:config")
    if config_err then return nil, error_envelope.wrap(config_err, "Read Shelf database configuration", { code = "shelf_database_unavailable" }) end
    local id = config and config.meta and config.meta.db_id
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Shelf database is missing",
            details = { code = "shelf_database_unavailable" } })
    end
    local db, open_err = sql.get(id)
    if open_err then return nil, error_envelope.wrap(open_err, "Open Shelf database", { code = "shelf_database_unavailable" }) end
    local value, err = run(db)
    local _, release_err = db:release()
    local failure = err or release_err
    if failure then return nil, error_envelope.wrap(failure, "Shelf storage operation", { code = "shelf_storage_failed" }) end
    return value, nil
end

function M.attach(db: Executor, catalog_id: string, attachment_id: string): ({}?, error?)
    local _, err = db:execute([[INSERT INTO example_shelf_attachments (catalog_id, attachment_id)
        VALUES ($1, $2) ON CONFLICT (attachment_id) DO NOTHING]], { catalog_id, attachment_id })
    if err then return nil, err end
    return {}, nil
end

function M.clear(db: Executor, attachment_id: string): ({}?, error?)
    local _, err = db:execute("DELETE FROM example_shelf_stock WHERE attachment_id=$1", { attachment_id })
    if err then return nil, err end
    return {}, nil
end

function M.remove(db: Executor, attachment_id: string): (integer?, error?)
    local result, err = db:execute("DELETE FROM example_shelf_attachments WHERE attachment_id=$1", { attachment_id })
    if err or not result then return nil, err end
    return result.rows_affected, nil
end

function M.apply_page(db: Executor, catalog_id: string, page: types.PluginFeed, reset: boolean): (boolean?, error?)
    if reset then
        local _, err = M.clear(db, page.attachment_id)
        if err then return nil, err end
    end
    for _, change in ipairs(page.changes) do
        local values = change.values and change.values["shelf.bin"]
        local bin = values and values[""]
        local _, err
        if change.op == "upsert" and type(bin) == "string" then
            _, err = db:execute([[INSERT INTO example_shelf_stock (catalog_id, product_id, bin, attachment_id)
                VALUES ($1, $2, $3, $4) ON CONFLICT (catalog_id, product_id)
                DO UPDATE SET bin=excluded.bin, attachment_id=excluded.attachment_id]],
                { catalog_id, change.product_id, bin, page.attachment_id })
        else
            _, err = db:execute([[DELETE FROM example_shelf_stock
                WHERE catalog_id=$1 AND product_id=$2 AND attachment_id=$3]],
                { catalog_id, change.product_id, page.attachment_id })
        end
        if err then return nil, err end
    end
    return true, nil
end

function M.match(db: Executor, request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    local bin = request.params.bin and request.params.bin.eq
    local after = request.after or ""
    local rows, err
    if bin then
        rows, err = db:query([[SELECT product_id FROM example_shelf_stock
            WHERE catalog_id=$1 AND bin=$2 AND product_id>$3 ORDER BY product_id LIMIT $4]],
            { request.catalog_id, bin, after, request.limit + 1 })
    else
        rows, err = db:query([[SELECT product_id FROM example_shelf_stock
            WHERE catalog_id=$1 AND product_id>$2 ORDER BY product_id LIMIT $3]],
            { request.catalog_id, after, request.limit + 1 })
    end
    if err or not rows then return nil, err end
    local ids: { string } = {}
    for i = 1, math.min(#rows, request.limit) do ids[i] = rows[i].product_id :: string end
    return { ids = ids, after = #rows > request.limit and ids[#ids] or nil }, nil
end

return M
