-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local error_envelope = require("error_envelope")

local M = {}
type DB = sql.DB
type Executor = DB | sql.Transaction
M.DB = DB

function M.with_db<T>(run: (DB) -> (T?, error?)): (T?, error?)
    local config, config_err = registry.get("example.third.persist:config")
    if config_err then return nil, error_envelope.wrap(config_err, "Read inspection database configuration", { code = "inspection_database" }) end
    local db, open_err = sql.get(config.meta.db_id :: string)
    if open_err then return nil, error_envelope.wrap(open_err, "Open inspection database", { code = "inspection_database" }) end
    local result, err = run(db)
    local _, release_err = db:release()
    local failure = err or release_err
    if failure then return nil, error_envelope.wrap(failure, "Inspection storage operation", { code = "inspection_storage" }) end
    return result, nil
end

function M.attach(db: Executor, catalog_id: string, attachment_id: string): ({}?, error?)
    local _, err = db:execute([[INSERT INTO example_third_attachment (attachment_id, catalog_id)
        VALUES ($1, $2) ON CONFLICT (attachment_id) DO NOTHING]], { attachment_id, catalog_id })
    if err then return nil, err end
    return {}, nil
end

function M.detach(db: Executor, attachment_id: string): ({}?, error?)
    local _, err = db:execute("DELETE FROM example_third_sample WHERE attachment_id=$1", { attachment_id })
    if err then return nil, err end
    return {}, nil
end

function M.delete(db: Executor, attachment_id: string): (integer?, error?)
    local result, err = db:execute("DELETE FROM example_third_attachment WHERE attachment_id=$1", { attachment_id })
    if err or not result then return nil, err end
    return result.rows_affected, nil
end

function M.record(db: Executor, catalog_id: string, attachment_id: string, product_id: string, sku: string): (boolean?, error?)
    local _, err = db:execute([[INSERT INTO example_third_sample (catalog_id, product_id, sku, attachment_id)
        VALUES ($1, $2, $3, $4) ON CONFLICT (catalog_id, product_id) DO NOTHING]], { catalog_id, product_id, sku, attachment_id })
    if err then return nil, err end
    return true, nil
end

function M.project(db: Executor, attachment_id: string, ids: { string }): (boolean?, error?)
    for _, id in ipairs(ids) do
        local _, err = db:execute([[UPDATE example_third_sample SET projected=1
            WHERE catalog_id=(SELECT catalog_id FROM example_third_attachment WHERE attachment_id=$1)
                AND product_id=$2 AND attachment_id=$1 AND projected=0]], { attachment_id, id })
        if err then return nil, err end
    end
    return true, nil
end

function M.match(db: Executor, catalog_id: string, sku: string?, after: string?, limit: integer): ({ ids: { string }, after: string? }?, error?)
    local rows, err
    if sku then
        rows, err = db:query([[SELECT product_id FROM example_third_sample
            WHERE catalog_id=$1 AND product_id>$2 AND sku=$3 AND projected=1 ORDER BY product_id LIMIT $4]],
            { catalog_id, after or "", sku, limit + 1 })
    else
        rows, err = db:query([[SELECT product_id FROM example_third_sample
            WHERE catalog_id=$1 AND product_id>$2 AND projected=1 ORDER BY product_id LIMIT $3]],
            { catalog_id, after or "", limit + 1 })
    end
    if err or not rows then return nil, err end
    local ids = {}
    for i = 1, math.min(#rows, limit) do ids[i] = rows[i].product_id :: string end
    return { ids = ids, after = #rows > limit and ids[limit] or nil }, nil
end

return M
