-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local db = require("db")
local estimate = require("estimate")
local test = require("test")

local MIGRATION = "kickside.work.time.migrations:01_time"

return { run = test.run_cases(function()
    test.describe("Time storage installation", function()
        test.it("registers one Time migration on the database selected by the host", function()
            local migrations = {}
            for _, entry in ipairs(assert(registry.find({ [".kind"] = "function.lua" }))) do
                if entry.meta.type == "migration" and entry.id:find("kickside.work.time.", 1, true) == 1 then
                    migrations[#migrations + 1] = entry.id
                    test.eq(entry.meta.target_db, "app:db")
                end
            end
            test.eq(#migrations, 1)
            test.eq(migrations[1], MIGRATION)
        end)
    end)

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

    test.describe("Time estimate comparison", function()
        test.it("requires both a worklog and an original estimate", function()
            test.is_false(estimate.over(0, 0, -1))
            test.is_false(estimate.over(60, 1, nil))
        end)

        test.it("compares strictly above the estimate, including a zero estimate", function()
            test.is_false(estimate.over(59, 1, 60))
            test.is_false(estimate.over(60, 1, 60))
            test.is_true(estimate.over(61, 1, 60))
            test.is_true(estimate.over(1, 1, 0))
        end)
    end)
end) }
