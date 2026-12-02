-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local error_envelope = require("error_envelope")
local registry = require("registry")
local sql = require("sql")

type DB = sql.DB
type Transaction = sql.Transaction
type Executor = DB | Transaction

local M = { DB = DB, Transaction = Transaction, Executor = Executor }

function M.db_id(): (string?, error?)
    local config, err = registry.get("kickside.work.planning:db_config")
    if err then return nil, err end
    local id = config and config.meta.db_id
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Planning target_db is unset.",
            details = { code = "planning_db_unconfigured" } })
    end
    return id, nil
end

function M.with_db<T>(run: (DB, string) -> (T?, error?)): (T?, error?)
    local id, err = M.db_id()
    if not id then return nil, err end
    local db, open_err = sql.get(id)
    if not db then return nil, open_err end
    local dialect, dialect_err = db:type()
    local value, run_err = nil, dialect_err
    if not dialect_err then value, run_err = run(db, dialect) end
    local final_err = error_envelope.cleanup(function() return db:release() end, run_err, "Planning database release failed")
    if final_err then return nil, final_err end
    return value, nil
end

function M.with_tx<T>(run: (Transaction, string) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db: DB, dialect: string): (T?, error?)
        local tx, err = db:begin()
        if not tx then return nil, err end
        local value, run_err = run(tx, dialect)
        if run_err then
            return nil, error_envelope.cleanup(function() return tx:rollback() end, run_err, "Planning transaction rollback failed")
        end
        local _, commit_err = tx:commit()
        if commit_err then return nil, commit_err end
        return value, nil
    end)
end

return M
