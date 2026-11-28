-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local registry = require("registry")
local test = require("test")
local database = require("database")
local catalog_fold = require("catalog_fold")
local faults = require("faults")

local CONFIG = "kickside.pim.persist:config"

local function define()
    test.describe("database access", function()
        test.it("uses the installed database target for a catalog round trip", function()
            test.eq(assert(registry.get(CONFIG)).meta.db_id, "app:db")
            local h = fixture.catalog({ bare = true })
            test.eq(assert(h.call("get_catalog", {})).catalog_id, h.id)
        end)

        test.it("reports catalog existence before and after creation", function()
            local h = fixture.catalog({ bare = true })
            test.eq(assert(h.call("get_catalog", {})).catalog_id, h.id)
            local absent, err = h.executor:call("app:pim_call", { op = "get_catalog", catalog_id = h.id .. "-missing" })
            test.is_nil(absent)
            test.eq(assert(err):kind(), errors.NOT_FOUND)
        end)


        test.it("refuses a read snapshot between bounded schema cleanup pages", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local released = assert(h.call("release", { items = {
                { product = { sku = "RDG-moss-40" }, expect_version = 1, channels = { "web" } },
                { product = { sku = "RDG-moss-41" }, expect_version = 1, channels = { "web" } },
            } }))
            for _, outcome in ipairs(released.outcomes) do test.eq(outcome.outcome, "released") end
            faults.arm(h.id, "pause_projection_on_schema")
            local result, append_err = h.call("apply_schema", { declaration = { remove = { channels = { "web" } } } })
            test.is_nil(result)
            test.not_nil(append_err)
            local events = fixture.events(h)
            local change = assert(events[#events])
            test.eq(change.type, "kickside.pim.events:schema.applied")
            local folded = assert(database.with_tx("one schema cleanup page", function(tx, dialect)
                return catalog_fold.fold(tx, dialect, h.id, { change }, change.seq, 1, 90)
            end))
            test.eq(folded.last_seq, change.seq - 1)
            local value, err = h.call("query", {})
            test.is_nil(value)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "schema_applying")
            test.eq(err:details().seq, change.seq)
            local projection = { kind = "kickside.pim:catalog_model" }
            test.eq(assert(h.call("resume_plugin_projection", projection)).status, "active")
            test.is_true(assert(h.call("settle", {})).done)
            test.not_nil(h.call("query", {}))
        end)

    end)


end
return { run = test.run_cases(define) }
