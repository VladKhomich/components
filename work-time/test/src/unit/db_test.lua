-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local db = require("db")
local test = require("test")

return { run = test.run_cases(function()
    test.describe("Time database cleanup", function()
        local function fail_operation(): (nil, error)
            return nil, errors.new({ kind = errors.CONFLICT, message = "operation failed", details = { code = "operation" } })
        end

        local function fail_cleanup(): (nil, error)
            return nil, errors.new({ kind = errors.UNAVAILABLE, message = "cleanup failed", details = { code = "cleanup" } })
        end

        local function check(result: unknown, err: error?)
            test.is_nil(result)
            local failure = assert(err)
            test.eq(failure:kind(), errors.UNAVAILABLE)
            local details = failure:details()
            test.eq(details.code, "cleanup")
            test.eq(details.operation_error.kind, errors.CONFLICT)
            test.eq(details.operation_error.details.code, "operation")
        end

        test.it("preserves the operation error when release also fails", function()
            local open = db.open
            db.open = function(): (db.DB?, error?) return ({ release = fail_cleanup } :: any), nil end
            local value, err = db.with_db(fail_operation)
            db.open = open
            check(value, err)
        end)

        test.it("preserves operation errors when transaction and snapshot rollbacks also fail", function()
            local handle = ({
                type = function() return sql.type.SQLITE, nil end,
                begin = function() return { rollback = fail_cleanup }, nil end,
            } :: any) :: db.DB
            check(db.with_tx(handle, fail_operation))
            check(db.with_snapshot(handle, fail_operation))
        end)
    end)
end) }
