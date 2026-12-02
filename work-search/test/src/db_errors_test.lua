-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local db = require("db")
local sql = require("sql")

local function using_db(handle: sql.DB, run: () -> (any?, error?)): (any?, error?)
    local open = db.open
    db.open = function() return handle, nil end
    local result, err = run()
    db.open = open
    return result, err
end

local function failure(code: string, kind: string, retryable: boolean): error
    return errors.new({ kind = kind, retryable = retryable, message = code, details = { code = code } })
end

return { run = test.run_cases(function()
    test.describe("Search database cleanup errors", function()
        local operation = failure("operation_failed", errors.INVALID, false)
        local rollback = failure("rollback_failed", errors.CONFLICT, false)
        local release = failure("release_failed", errors.UNAVAILABLE, true)

        test.it("retains a read error when release also fails", function()
            local handle: any = { release = function() return nil, release end }
            local result, err = using_db(handle, function()
                return db.with_db(function() return nil, operation end)
            end)
            test.is_nil(result)
            local actual = assert(err)
            test.eq(actual:kind(), release:kind())
            test.eq(actual:retryable(), release:retryable())
            local details = actual:details()
            test.eq(details.cause.details.code, "release_failed")
            test.eq(details.operation_error.kind, operation:kind())
            test.eq(details.operation_error.details.code, "operation_failed")
        end)

        test.it("retains the operation, rollback and release errors together", function()
            local tx = { rollback = function() return nil, rollback end }
            local handle: any = {
                type = function() return sql.type.SQLITE end,
                begin = function() return tx, nil end,
                release = function() return nil, release end,
            }
            local result, err = using_db(handle, function()
                return db.with_tx(function() return nil, operation end)
            end)
            test.is_nil(result)
            local actual = assert(err)
            test.eq(actual:kind(), release:kind())
            local details = actual:details()
            test.eq(details.cause.details.code, "release_failed")
            local rolled_back = details.operation_error
            test.eq(rolled_back.kind, rollback:kind())
            test.eq(rolled_back.details.cause.details.code, "rollback_failed")
            test.eq(rolled_back.details.operation_error.details.code, "operation_failed")
        end)

        test.it("retains a PostgreSQL snapshot setup error when rollback also fails", function()
            local tx = {
                execute = function() return nil, operation end,
                rollback = function() return nil, rollback end,
            }
            local handle: any = {
                type = function() return sql.type.POSTGRES end,
                begin = function() return tx, nil end,
                release = function() return true, nil end,
            }
            local read = false
            local result, err = using_db(handle, function()
                return db.with_snapshot(function()
                    read = true
                    return true, nil
                end)
            end)
            test.is_false(read)
            test.is_nil(result)
            local actual = assert(err)
            test.eq(actual:kind(), rollback:kind())
            test.eq(actual:retryable(), rollback:retryable())
            local details = actual:details()
            test.eq(details.cause.details.code, "rollback_failed")
            test.eq(details.operation_error.details.code, "operation_failed")
        end)
    end)
end) }
