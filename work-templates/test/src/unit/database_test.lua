-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local sql = require("sql")
local test = require("test")

local function check_cleanup_error(err: error?, cleanup_code: string)
    local failure = assert(err)
    test.eq(failure:kind(), errors.UNAVAILABLE)
    test.is_false(failure:retryable())
    local details = assert(failure:details())
    test.eq(details.code, cleanup_code)
    test.eq(details.operation_error.kind, errors.CONFLICT)
    test.eq(details.operation_error.message, "operation refused")
    test.is_true(details.operation_error.retryable)
    test.eq(details.operation_error.details.code, "operation_refused")
end

return { run = test.run_cases(function()
    test.describe("Work Templates database errors", function()
        local operation_error = errors.new({ kind = errors.CONFLICT, message = "operation refused", retryable = true,
            details = { code = "operation_refused" } })

        test.it("preserves both an operation error and a database release error", function()
            local release_error = errors.new({ kind = errors.UNAVAILABLE, message = "release refused", retryable = false,
                details = { code = "release_refused" } })
            local handle: unknown = { release = function() return nil, release_error end }
            local open = database.open
            database.open = function() return handle :: sql.DB, nil end
            local value, err = database.with_db(function() return nil, operation_error end)
            database.open = open

            test.is_nil(value)
            check_cleanup_error(err, "release_refused")
        end)

        test.it("preserves both an operation error and a transaction rollback error", function()
            local rollback_error = errors.new({ kind = errors.UNAVAILABLE, message = "rollback refused", retryable = false,
                details = { code = "rollback_refused" } })
            local transaction = { rollback = function() return nil, rollback_error end }
            local handle: unknown = { begin = function() return transaction, nil end }
            local value, err = database.with_tx(handle :: sql.DB, function() return nil, operation_error end)

            test.is_nil(value)
            check_cleanup_error(err, "rollback_refused")
        end)
    end)
end) }
