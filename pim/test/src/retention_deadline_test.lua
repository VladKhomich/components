-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local fixture = require("fixture")
local database = require("database")
local time = require("time")
local function define()
    test.describe("retention eligibility deadlines", function()
        test.it("starts Core retention from the host service declaration", function()
            local service = assert(registry.get("kickside.core.retention.service:sweeper.service"))
            test.is_true(service.data.lifecycle.auto_start)
        end)
        test.it("checkpoints the completed retention sweep", function()
            local result = assert(fixture.retain())
            test.is_true(result.success, tostring(result.error))
            test.is_true(result.sweep_complete)
            local db = assert(database.open())
            local position = database.retention_position(db)
            assert(db:release())
            test.eq(position.catalog_id, "")
            test.eq(tonumber(position.inclusive), 0)
            test.eq(position.product_after, "")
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
