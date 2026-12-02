-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
type DB = sql.DB
type Transaction = sql.Transaction
type Executor = DB | Transaction
local M = { DB = DB, Transaction = Transaction, Executor = Executor }

function M.open(): (DB?, error?)
    local entry, err = registry.get("kickside.work.templates:db_config")
    if err then return nil, err end
    local id = entry and entry.meta.db_id
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Templates database is not configured",
            details = { code = "template_database_unavailable" } })
    end
    return sql.get(id)
end

function M.with_db<T>(run: (DB) -> (T?, error?)): (T?, error?)
    local db, err = M.open()
    if err or not db then return nil, err end
    local value, run_err = run(db)
    local _, release_err = db:release()
    if run_err or release_err then return nil, run_err or release_err end
    return value, nil
end

function M.with_tx<T>(db: DB, run: (Transaction) -> (T?, error?)): (T?, error?)
    local tx, err = db:begin()
    if err or not tx then return nil, err end
    local value, run_err = run(tx)
    if run_err or value == nil then
        local _, cleanup_err = tx:rollback()
        return nil, run_err or cleanup_err
    end
    local _, commit_err = tx:commit()
    if commit_err then return nil, commit_err end
    return value, nil
end

return M
