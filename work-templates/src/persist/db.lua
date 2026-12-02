-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local error_envelope = require("error_envelope")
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
    local final_err = error_envelope.cleanup(function() return db:release() end, run_err, "Templates database release failed")
    if final_err then return nil, final_err end
    return value, nil
end

function M.with_tx<T>(db: DB, run: (Transaction) -> (T?, error?)): (T?, error?)
    local tx, err = db:begin()
    if err or not tx then return nil, err end
    local value, run_err = run(tx)
    if run_err or value == nil then
        return nil, error_envelope.cleanup(function() return tx:rollback() end, run_err, "Templates transaction rollback failed")
    end
    local _, commit_err = tx:commit()
    if commit_err then return nil, commit_err end
    return value, nil
end

return M
