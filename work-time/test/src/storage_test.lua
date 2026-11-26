-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local estimate = require("estimate")
local test = require("test")

local MIGRATION = "kickside.work.time.migrations:01_time"

return { run = test.run_cases(function()
    test.describe("Time storage installation", function()
        test.it("applies one Time migration to the database selected by the host", function()
            local db = assert(sql.get("app:db"))
            local rows, err = db:query("SELECT id FROM _migrations WHERE id LIKE $1", { "kickside.work.time%" })
            assert(db:release())
            assert(rows, tostring(err))
            test.eq(#rows, 1)
            test.eq(rows[1].id, MIGRATION)
            test.eq(assert(registry.get(MIGRATION)).meta.target_db, "app:db")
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
