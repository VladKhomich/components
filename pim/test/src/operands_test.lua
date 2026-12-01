-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The operands $now and $actor in a filter tree, and time keys that order
-- fractional seconds with whole seconds.
local test = require("test")
local fixtures = require("fixtures")

type Map = { [string]: unknown }

local function define()
    test.describe("operands", function()
        test.it("resolves $actor and $now where a value is taken", function()
            local h = fixtures.catalog()
            test.eq(fixtures.ids(h, fixtures.leaf("at", "lt", { ["$now"] = "P0D" })), "r1,r2,r3,r4")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "gt", { ["$now"] = "P36500D" })), "")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "lt", { ["$now"] = "-P36500D" })), "")
            test.eq(fixtures.ids(h, fixtures.leaf("color", "neq", { ["$actor"] = "id" })), "r1,r2,r3,r4,r5,r6,r7,r8")
            test.eq(fixtures.ids(h, fixtures.leaf("color", "in", { "moss", { ["$actor"] = "id" } })), "r1,r2")
        end)

        test.it("reads $now offsets in weeks, days, hours, minutes and seconds", function()
            local h = fixtures.catalog()
            for _, offset in ipairs({ "PT0S", "-PT1H", "-P2W", "-P1DT2H3M4S", "PT90M" }) do
                local _, err = fixtures.run(h, fixtures.leaf("at", "lt", { ["$now"] = offset }))
                test.is_nil(err, offset)
            end
        end)

        test.it("refuses unknown operands, offsets and misplaced operands", function()
            local h = fixtures.catalog()
            local refused: { Map } = {
                fixtures.leaf("color", "eq", { ["$actor"] = "groups" }),
                fixtures.leaf("color", "eq", { ["$actor"] = "name" }),
                fixtures.leaf("color", "eq", { ["$thing"] = "id" }),
                fixtures.leaf("color", "eq", { ["$actor"] = "id", extra = 1 }),
                fixtures.leaf("at", "lt", { ["$now"] = "soon" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P" }),
                fixtures.leaf("at", "lt", { ["$now"] = "PT" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P1M" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P1Y" }),
                fixtures.leaf("at", "lt", { ["$now"] = 5 }),
                fixtures.leaf("at", "lt", { ["$now"] = "P99999999999999D" }),
                fixtures.leaf("size", "lt", { ["$now"] = "P0D" }),
                fixtures.leaf("size", "eq", { ["$actor"] = "id" }),
            }
            for i, where in ipairs(refused) do
                local _, err = fixtures.run(h, where)
                test.not_nil(err, "case " .. i)
            end
        end)
    end)

    test.describe("time keys", function()
        test.it("orders fractional seconds with whole seconds", function()
            local h = fixtures.catalog()
            local plain = "2026-01-01T00:00:00Z"
            local result = assert(h.call("apply", { items = { { product = { sku = "r5" }, expect_version = "any",
                set = { { attr = "test.at", value = "2026-01-01T00:00:00.5Z" } } } } }))
            test.eq(result.outcomes[1].outcome, "updated")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "gt", plain)), "r2,r3,r4,r5")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "eq", "2026-01-01T00:00:00.500Z")), "r5")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "lt", "2026-01-01T00:00:00.9Z")), "r1,r5")
            test.eq(fixtures.ids(h, fixtures.leaf("at", "eq", "2026-01-01T00:00:00.0Z")), "r1")
        end)
    end)
end

return { run = test.run_cases(define) }
