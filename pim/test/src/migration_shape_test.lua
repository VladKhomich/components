-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local database_shape = require("database_shape")
local registry = require("registry")
local database = require("database")
local funcs = require("funcs")
local sql = require("sql")

local function define()
    test.describe("initial catalog schema", function()
        test.it("registers only the initial catalog migration", function()
            local entries = assert(registry.find({ ["meta.type"] = "migration" }))
            local ids = {}
            for _, entry in ipairs(entries) do
                if tostring(entry.id):match("^kickside.pim.migrations:") then ids[#ids + 1] = tostring(entry.id) end
            end
            test.eq(#ids, 1)
            test.eq(ids[1], "kickside.pim.migrations:01_catalog")
        end)
        test.it("creates durable tables without seeding a retention position", function()
            local live = assert(database.open())
            local dialect = live:type()
            if dialect == "postgres" then assert(live:execute("CREATE SCHEMA pim_migration")) end
            assert(live:release())

            local migration = assert(funcs.call("kickside.pim.migrations:01_catalog", {
                database_id = "app:migration_db", id = "pim_initial_catalog",
            }))
            test.eq(migration.applied, 1, tostring(migration.error))

            local db = assert(sql.get("app:migration_db"))
            for _, name in ipairs({ "merge", "release_job", "schema_work", "retention", "asset" }) do
                local exists, err = database_shape.table_exists(db, dialect, "kickside_pim_" .. name)
                test.is_nil(err, tostring(err))
                test.is_true(exists, name)
            end
            local cleanup_exists, cleanup_err = database_shape.table_exists(db, dialect, "kickside_pim_cleanup")
            test.is_nil(cleanup_err, tostring(cleanup_err))
            test.is_false(cleanup_exists)
            local rows = assert(db:query("SELECT owner_id FROM kickside_pim_retention", {}))
            assert(db:release())
            if dialect == "postgres" then
                live = assert(database.open())
                assert(live:execute("DROP SCHEMA pim_migration CASCADE"))
                assert(live:release())
            end
            test.eq(#rows, 0)
        end)
        test.it("requires a captured generation in proposal storage", function()
            local db = assert(database.open())
            local statement = db:type() == "postgres" and
                "SELECT column_name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'kickside_pim_proposal' AND column_name = 'generation' AND is_nullable = 'NO'" or
                "SELECT name FROM pragma_table_info('kickside_pim_proposal') WHERE name = 'generation' AND \"notnull\" = 1"
            local rows = assert(db:query(statement, {}))
            assert(db:release())
            test.eq(#rows, 1)
        end)
        test.it("indexes retired product eligibility by catalog, state and time", function()
            local db = assert(database.open())
            local statement = db:type() == "postgres" and
                "SELECT indexdef AS definition FROM pg_indexes WHERE indexname='kickside_pim_product_retention'" or
                "SELECT sql AS definition FROM sqlite_master WHERE type='index' AND name='kickside_pim_product_retention'"
            local rows = assert(db:query(statement, {}))
            db:release()
            test.eq(#rows, 1)
            local definition = rows[1].definition
            test.not_nil(definition:find("catalog_id, state, state_at", 1, true))
            test.not_nil(definition:find("state <> 'live'", 1, true))
        end)
        test.it("keeps the pending release page's position in its frozen command alone", function()
            local db = assert(database.open())
            local statement = db:type() == "postgres" and
                "SELECT column_name AS name FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'kickside_pim_release_job'" or
                "PRAGMA table_info(kickside_pim_release_job)"
            local columns = assert(db:query(statement, {}))
            assert(db:release())
            local names: { [string]: boolean } = {}
            for _, column in ipairs(columns) do names[column.name] = true end
            test.is_true(names.batch)
            test.is_true(names.after_product)
            test.is_nil(names.batch_after)
        end)
    end)
end
return { run = test.run_cases(define) }
