-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
type DB = sql.DB
type Transaction = sql.Transaction
type Executor = DB | Transaction
local M = { DB = DB, Transaction = Transaction, Executor = Executor }

function M.open(): (DB?, error?)
    local entry, err = registry.get("kickside.work.time:db_config")
    if err then return nil, err end
    local id = entry and entry.meta.db_id
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Time database is not configured",
            details = { code = "time_database_unavailable" } })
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

local function snapshot<T>(db: DB, read: (Transaction) -> (T?, error?)): (T?, error?)
    local dialect, err = db:type()
    if err then return nil, err end
    local tx, begin_err = db:begin()
    if begin_err or not tx then return nil, begin_err end
    local failure: error?
    if dialect == sql.type.POSTGRES then
        local _, isolation_err = tx:execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY")
        failure = isolation_err
        if not failure then _, failure = tx:execute("SET LOCAL statement_timeout = '10s'") end
    end
    local value: T?
    if not failure then value, failure = read(tx) end
    local _, rollback_err = tx:rollback()
    if failure or rollback_err then return nil, failure or rollback_err end
    return value, nil
end

function M.with_snapshot<T>(read: (Transaction) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db: DB): (T?, error?) return snapshot(db, read) end)
end

return M
