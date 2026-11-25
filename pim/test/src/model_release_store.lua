-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")

local M = {}

function M.guard(ex)
    return {
        transaction = ex,
        query = function(_, statement, args)
            if statement:find("kickside_job", 1, true) then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "direct Jobs queue read denied",
                    details = { code = "direct_job_read_denied" } })
            end
            return ex:query(statement, args)
        end,
    }
end

function M.with_tx(what, callback)
    return database.with_tx(what, function(tx, dialect)
        return callback(M.guard(tx), dialect)
    end)
end

return M
