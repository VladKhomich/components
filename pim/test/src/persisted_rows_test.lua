-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local fixture = require("fixture")
local registry = require("registry")
local test = require("test")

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


        test.it("refuses a read snapshot while schema work is active", function()
            local catalog = fixture.catalog({ bare = true })
            assert(db.with_tx("seed schema work", function(tx: unknown): (boolean?, error?)
                local _, err = tx:execute("INSERT INTO kickside_pim_schema_work (catalog_id, seq) VALUES ($1, 1000)", { catalog.id })
                return err == nil, err
            end))
            local value, err = catalog.call("query", {})
            assert(db.with_tx("clear schema work", function(tx: unknown): (boolean?, error?)
                local _, err = tx:execute("DELETE FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog.id })
                return err == nil, err
            end))
            test.is_nil(value)
            test.not_nil(err)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "schema_applying")
            test.eq(err:details().seq, 1000)
        end)
    end)


end
return { run = test.run_cases(define) }
