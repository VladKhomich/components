-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local database = require("database")
local clock = require("clock")
local funcs = require("funcs")
local time = require("time")
local retention_service = require("retention_service")
local function define()
    test.describe("retention eligibility deadlines", function()
        test.it("writes the initial retention position on its first sweep", function()
            local db = assert(database.open())
            assert(db:execute("DELETE FROM kickside_pim_retention WHERE owner_id = 'pim'", {}))
            assert(db:release())

            local result, err = funcs.call("kickside.pim.jobs:owner", {})
            test.is_nil(err, tostring(err))
            test.not_nil(result)
            test.is_true(result.success, tostring(result.error))

            db = assert(database.open())
            local rows = assert(db:query([[
                SELECT catalog_id, inclusive, product_after FROM kickside_pim_retention WHERE owner_id = 'pim'
            ]], {}))
            assert(db:release())
            test.eq(#rows, 1)
            test.eq(rows[1].catalog_id, "")
            test.eq(tonumber(rows[1].inclusive), 0)
            test.eq(rows[1].product_after, "")
        end)
        test.it("collects future trash through the real retention service without another write or wake", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
            assert(h.call("apply", { items = { { product = { sku = "DEADLINE" }, create = { family = "generic" } } } }))
            assert(h.call("apply", { items = { { product = { sku = "DEADLINE" }, expect_version = "any", delete = true } } }))
            local db = assert(database.open())
            assert(db:execute("UPDATE kickside_pim_product SET state_at=$1 WHERE catalog_id=$2 AND sku='DEADLINE'", { clock.offset(-86400 + 2), h.id }))
            db:release()
            local collected, err = retention_service.observe(function(): (boolean?, error?)
                local db, derr = database.open()
                if derr then return nil, derr end
                local rows, rerr = db:query("SELECT state FROM kickside_pim_product WHERE catalog_id=$1 AND sku='DEADLINE'", { h.id })
                db:release()
                if rerr then return nil, rerr end
                return rows[1].state == "purged", nil
            end)
            test.is_nil(err, tostring(err))
            test.is_true(collected)

        end)
        test.it("reports the next future row eligibility after a complete owner pass", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
            assert(h.call("apply", { items = { { product = { sku = "FUTURE" }, create = { family = "generic" } } } }))
            assert(h.call("apply", { items = { { product = { sku = "FUTURE" }, expect_version = "any", delete = true } } }))
            local stamp
            for _, event in ipairs(fixture.events(h)) do
                if event.type == "kickside.pim.events:product.deleted" then stamp = event.body.at end
            end
            local deleted_at = assert(time.parse(time.RFC3339, assert(stamp), time.utc))
            local report = assert(fixture.retain())
            test.eq(report.deadline_ms, math.floor(deleted_at:unix_nano() / time.MILLISECOND) + 86401000)
        end)
    end)
end
return { run = test.run_cases(define) }
