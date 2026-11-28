-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local contract = require("contract")
local funcs = require("funcs")
local fixture = require("fixture")
local database = require("database")

local function define()
    test.describe("retention sweep budgets", function()
        test.it("visits each catalog once per sweep round in byte order at the minimum visit budget", function()
            for _ = 1, 5 do fixture.catalog({ bare = true }) end
            test.is_true(assert(fixture.retain()).success)
            local settings = assert(assert(contract.get("kickside.settings:settings")):open())
            local previous = assert(settings:get_namespace({ namespace = "kickside.pim" })).values.maintenance_catalogs
            assert(assert(settings:set({ namespace = "kickside.pim", key = "maintenance_catalogs", value = 1, actor_id = "harness" })).success)
            local db = assert(database.open())
            local ids = {}
            local order = db:type() == "sqlite" and "COLLATE BINARY" or 'COLLATE "C"'
            local rows = assert(db:query("SELECT catalog_id FROM kickside_pim_catalog ORDER BY catalog_id " .. order, {}))
            for _, row in ipairs(rows) do ids[#ids + 1] = row.catalog_id end
            local rounds = {}
            for round = 1, 2 do
                local positions = {}
                for _ = 1, #ids do
                    local out = assert(funcs.call("kickside.pim.jobs:owner", {}))
                    local cursor = database.retention_position(db)
                    positions[#positions + 1] = { id = cursor.catalog_id, visits = out.catalogs, complete = out.sweep_complete }
                    if out.sweep_complete then break end
                end
                rounds[round] = positions
            end
            assert(db:release())
            assert(assert(settings:set({ namespace = "kickside.pim", key = "maintenance_catalogs", value = previous, actor_id = "harness" })).success)
            for _, positions in ipairs(rounds) do
                test.eq(#positions, #ids)
                for i, position in ipairs(positions) do
                    test.eq(position.visits, 1)
                    test.eq(position.id, i < #ids and ids[i] or "")
                    test.eq(position.complete, i == #ids)
                end
            end
        end)
    end)
end

return { run = test.run_cases(define) }
