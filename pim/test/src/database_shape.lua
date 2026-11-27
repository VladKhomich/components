-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local M = {}

-- table_exists answers whether the database holds a table named name.
function M.table_exists(db: sql.DB, dialect: string, name: string): (boolean?, error?)
    local statement = dialect == sql.type.POSTGRES and "SELECT 1 AS present WHERE to_regclass($1) IS NOT NULL"
        or "SELECT 1 AS present FROM sqlite_master WHERE type = 'table' AND name = $1"
    local rows, err = db:query(statement, { name })
    if err then return nil, err end
    return rows ~= nil and #rows > 0, nil
end

return M
