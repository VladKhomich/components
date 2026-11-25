-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local merge_rows = require("merge_rows")
local history = require("history")
local store = require("store")
local db = require("db")
local fixture = require("fixture")
local persist_types = require("persist_types")
local registry = require("registry")
local test = require("test")
local types = require("types")

local CONFIG = "kickside.pim.persist:config"

local function define()
    local configured = assert(registry.get(CONFIG)).meta.db_id
    test.describe("database access", function()
        test.it("returns the installed target or a coded error when db_id is unset", function()
            local id, err = db.db_id()
            if configured == "" then
                test.is_nil(id)
                test.not_nil(err)
                test.eq(err:kind(), errors.UNAVAILABLE)
                test.eq(err:details().code, "database_unavailable")
            else
                test.is_nil(err)
                test.eq(id, configured)
            end
        end)
        if configured == "" then return end

        test.it("rolls back writes when a transaction callback returns an error", function()
            local catalog = fixture.catalog({ bare = true })
            local rejected = errors.new({ kind = errors.INVALID, message = "rollback test", details = { code = "rollback_test" } })
            local value, err = db.with_tx("rollback test", function(tx: persist_types.Executor): (boolean?, error?)
                assert(tx:execute("INSERT INTO kickside_pim_schema_work (catalog_id, seq) VALUES ($1, 1000)", { catalog.id }))
                return true, rejected
            end)
            test.is_nil(value)
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "rollback_test")
            local rows = assert(db.with_db(function(ex: persist_types.Executor)
                return ex:query("SELECT seq FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog.id })
            end))
            test.eq(#rows, 0)
        end)

        test.it("refuses a read snapshot while schema work is active", function()
            local catalog = fixture.catalog({ bare = true })
            assert(db.with_tx("seed schema work", function(tx: persist_types.Executor): (boolean?, error?)
                local _, err = tx:execute("INSERT INTO kickside_pim_schema_work (catalog_id, seq) VALUES ($1, 1000)", { catalog.id })
                return err == nil, err
            end))
            local called = false
            local value, snapshot, err = db.with_snapshot(catalog.id, function(_: persist_types.Executor, _: types.Catalog): (boolean?, error?)
                called = true
                return true, nil
            end)
            assert(db.with_tx("clear schema work", function(tx: persist_types.Executor): (boolean?, error?)
                local _, err = tx:execute("DELETE FROM kickside_pim_schema_work WHERE catalog_id = $1", { catalog.id })
                return err == nil, err
            end))
            test.is_nil(value)
            test.is_nil(snapshot)
            test.is_false(called)
            test.not_nil(err)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "schema_applying")
            test.eq(err:details().seq, 1000)
        end)
    end)

    test.describe("persisted rows", function()
        test.it("returns malformed persisted JSON as a native error", function()
            local db = { query = function() return { { product_id = "product", sku = "sku", family = "generic", root_id = "product",
                level = 0, is_item = 1, version = 1, status = "active", state = "live", document = "{", source_seq = "{}" } }, nil end }
            local value, err = store.product(db :: persist_types.Executor, "catalog", "product")
            test.is_nil(value)
            test.not_nil(err)
            test.eq(err:kind(), errors.INTERNAL)
            test.eq(err:details().code, "row_corrupt")
            test.eq(err:details().field, "document")
        end)
        test.it("refuses missing required persisted JSON instead of replacing it with an empty object", function()
            for _, field in ipairs({ "document", "source_seq" }) do
                local row = { product_id = "product", sku = "sku", family = "generic", root_id = "product",
                    level = 0, is_item = 1, version = 1, status = "active", state = "live", document = "{}", source_seq = "{}" }
                row[field] = nil
                local value, err = store.from_row(row :: persist_types.Row)
                test.is_nil(value)
                test.eq(err:kind(), errors.INTERNAL)
                test.eq(err:details().code, "row_corrupt")
                test.eq(err:details().field, field)
            end
        end)
        test.it("returns a malformed reference position as a native error", function()
            local db = { query = function() return { { product_id = "product", attribute_id = 1, ctx = "", path = "bad" } }, nil end }
            local rows, err = merge_rows.references(db :: persist_types.Executor, "catalog", "term", "v:term", 1)
            test.is_nil(rows)
            test.not_nil(err)
            test.eq(err:kind(), errors.INTERNAL)
            test.eq(err:details().code, "row_corrupt")
            test.eq(err:details().field, "path")
        end)
        test.it("rejects malformed history JSON", function()
            local db = { query = function() return { { seq = 1, n = 1, subject = "p:x", kind = "value", actor = "a", at = "now", before = "{" } }, nil end }
            local value, _, err = history.page(db :: persist_types.Executor, "catalog", { limit = 10 })
            test.is_nil(value)
            test.not_nil(err)
            test.eq(err:details().code, "row_corrupt")
        end)
    end)

end
return { run = test.run_cases(define) }
