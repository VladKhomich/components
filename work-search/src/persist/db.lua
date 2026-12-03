-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local error_envelope = require("error_envelope")
local sql = require("sql")
local registry = require("registry")

type Transaction = sql.Transaction
type Executor = sql.DB | Transaction
local M = { Transaction = Transaction, Executor = Executor }

local function db_id(): (string?, error?)
    local entry, err = registry.get("kickside.work.search:db_config")
    if err then return nil, err end
    local id = entry and entry.meta.db_id
    if type(id) ~= "string" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Work Search database is not configured",
            details = { code = "search_unavailable" } })
    end
    return id, nil
end

function M.open(): (sql.DB?, error?)
    local id, err = db_id()
    if err or not id then return nil, err end
    return sql.get(id)
end

function M.with_db<T>(read: (sql.DB) -> (T?, error?)): (T?, error?)
    local db, err = M.open()
    if err or not db then return nil, err end
    local value, read_err = read(db)
    local final_err = error_envelope.cleanup(function() return db:release() end, read_err, "Work Search database release failed")
    if final_err then return nil, final_err end
    return value, nil
end

local function transaction<T>(read_only: boolean, run: (Transaction, boolean) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db: sql.DB): (T?, error?)
        local dialect, type_err = db:type()
        if type_err then return nil, type_err end
        local sqlite = dialect == sql.type.SQLITE
        local tx, err = db:begin()
        if err or not tx then return nil, err end
        if read_only and not sqlite then
            local _, snapshot_err = tx:execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY", {})
            err = snapshot_err
        end
        local result: T?
        if not err then result, err = run(tx, sqlite) end
        if err or read_only then
            err = error_envelope.cleanup(function() return tx:rollback() end, err, "Work Search transaction rollback failed")
        else
            local _, commit_err = tx:commit()
            err = commit_err
        end
        if err then return nil, err end
        return result, nil
    end)
end

function M.with_tx<T>(run: (Transaction, boolean) -> (T?, error?)): (T?, error?)
    return transaction(false, run)
end

function M.with_snapshot<T>(read: (Transaction, boolean) -> (T?, error?)): (T?, error?)
    return transaction(true, read)
end

return M
