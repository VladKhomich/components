-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local time = require("time")
local types = require("types")

local M = {}
local CONFIG = "kickside.work.persist:config"

local function unavailable(message: string, cause: error?): error
    if cause then message = message .. ": " .. tostring(cause) end
    return errors.new({ kind = errors.UNAVAILABLE, message = message, details = { code = "database_unavailable" } })
end

function M.db_id(): (string?, error?)
    local entry, err = registry.get(CONFIG)
    if err then return nil, unavailable("work database configuration unavailable", err) end
    local id = entry and (entry.meta or {}).db_id
    if type(id) ~= "string" or id == "" then return nil, unavailable("work database is not configured") end
    return id, nil
end

function M.open(): (sql.DB?, error?)
    local id, err = M.db_id()
    if err or not id then return nil, err end
    local db, open_err = sql.get(id)
    if open_err or not db then return nil, unavailable("work database unavailable", open_err) end
    return db, nil
end

function M.with_db<T>(run: (sql.DB, string) -> (T?, error?)): (T?, error?)
    local db, err = M.open()
    if err or not db then return nil, err end
    local result, run_err = run(db, db:type())
    local _, release_err = db:release()
    if run_err or release_err then return nil, run_err or release_err end
    return result, nil
end

function M.read_snapshot(tx: sql.Transaction, deadline: types.Deadline?, dialect: string): error?
    if dialect == sql.type.POSTGRES then
        local _, err = tx:execute("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY", {})
        if err then return err end
    end
    if not deadline then return nil end
    local remaining = math.floor((deadline.ns - time.now():unix_nano()) / 1000000)
    if remaining < 1 then
        return errors.new({ kind = errors.TIMEOUT, message = "read deadline passed", details = { code = "read_deadline" } })
    end
    if dialect == sql.type.POSTGRES then
        local _, err = tx:execute("SET LOCAL statement_timeout = '" .. remaining .. "ms'", {})
        return err
    end
    return nil
end

local function transaction<T>(snapshot: boolean, deadline: types.Deadline?, run: (sql.Transaction, string) -> (T?, error?), db: sql.DB?): (T?, error?)
    local function on_db(db: sql.DB, dialect: string): (T?, error?)
        local tx, err = db:begin()
        if err or not tx then return nil, err end
        local result: T?
        if snapshot then err = M.read_snapshot(tx, deadline, dialect) end
        if not err then result, err = run(tx, dialect) end
        local finish_err: error?
        if err or snapshot then
            local _, rollback_err = tx:rollback()
            finish_err = rollback_err
        else
            local _, commit_err = tx:commit()
            finish_err = commit_err
        end
        if err or finish_err then return nil, err or finish_err end
        return result, nil
    end
    if db then return on_db(db, db:type()) end
    return M.with_db(on_db)
end

function M.with_tx<T>(run: (sql.Transaction, string) -> (T?, error?), db: sql.DB?): (T?, error?)
    return transaction(false, nil, run, db)
end

function M.with_snapshot<T>(deadline: types.Deadline?, run: (sql.Transaction, string) -> (T?, error?), db: sql.DB?): (T?, error?)
    return transaction(true, deadline, run, db)
end

return M
