-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local registry = require("registry")

type Executor = sql.DB | sql.Transaction
local M = { Executor = Executor }

function M.with_db<T>(run: (sql.DB) -> (T?, error?)): (T?, error?)
    local config, config_err = registry.get("example.shelf:db_config")
    if not config then return nil, config_err end
    local db, err = sql.get(config.meta.db_id :: string)
    if not db then return nil, err end
    local value, run_err = run(db)
    local _, release_err = db:release()
    if run_err or release_err then return nil, run_err or release_err end
    return value, nil
end

function M.with_tx<T>(run: (sql.Transaction) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db: sql.DB): (T?, error?)
        local tx, err = db:begin()
        if not tx then return nil, err end
        local value, run_err = run(tx)
        if run_err then
            tx:rollback()
            return nil, run_err
        end
        local _, commit_err = tx:commit()
        if commit_err then return nil, commit_err end
        return value, nil
    end)
end

return M
