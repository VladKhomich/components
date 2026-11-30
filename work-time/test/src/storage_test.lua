-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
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
