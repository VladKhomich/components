-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local fixture = require("fixture")
local funcs = require("funcs")
local contract = require("contract")
local registry = require("registry")
local steps = require("steps")
local database = require("database")
local test = require("test")
local database_shape = require("database_shape")
local types = require("types")

local TEXT = "kickside.pim.types:text"
local INTEGER = "kickside.pim.types:integer"
local CHECK = "app:rebuild_readiness_check"

local function change(h: fixture.Handle, declaration: types.Declaration): types.SchemaResult
    local out, err = h.call("apply_schema", { declaration = declaration })
    assert(out and not err, tostring(err))
    return out :: types.SchemaResult
end

local function head(h: fixture.Handle): types.SchemaView
    return assert(h.call("get_schema", {})) :: types.SchemaView
end

-- A corrupt trashed product blocks the worker without affecting live values
-- under schema admission. Return a function that repairs it and completes backfill.
local function pause_rebuild(h: fixture.Handle): () -> ()
    local retired = steps.one(h, { product = { sku = "RETIRED" }, create = {} }).product_id
    test.is_true(steps.one(h, { product = { id = retired }, expect_version = 1, delete = true }).trashed)
    local function write_document(document: string)
        local db = assert(database.open())
        assert(db:execute("UPDATE kickside_pim_product SET document = $1 WHERE catalog_id = $2 AND product_id = $3",
            { document, h.id, retired }))
        assert(db:release())
    end
    write_document("{broken")
    return function()
        write_document("{}")
        assert(h.call("rebuild", {}))
        steps.rebuilt(h)
    end
end

local function expect_rebuilding(h: fixture.Handle, request: types.QueryRequest)
    local result, err = h.call("query", request)
    test.is_nil(result)
    test.eq(err:kind(), errors.UNAVAILABLE)
    test.eq(err:details().code, "index_rebuilding")
    test.is_true(err:retryable())
end

local function define()
    test.describe("index rebuilds", function()
        test.it("plans a key index within the command deadline on a large catalog", function()
            local h = fixture.catalog({ bare = true })
            change(h, { aspects = { { namespace = "core", attributes = {
                { code = "name", type = TEXT }, { code = "description", type = TEXT },
            } } } })
            local seed = steps.one(h, { product = { sku = "SEED" }, create = {}, set = {
                { attr = "core.name", value = "compatible key" },
                { attr = "core.description", value = string.rep("A catalog product description. ", 25) },
            } }).product_id

            -- Clone a valid live document and its usage in bulk to exercise admission
            -- at storage-audit scale without timing product creation.
            local db = assert(database.open())
            local tx = assert(db:begin())
            assert(tx:execute([[WITH RECURSIVE numbers(n) AS (
                SELECT 1 UNION ALL SELECT n+1 FROM numbers WHERE n < 439999
            )
            INSERT INTO kickside_pim_product(catalog_id, product_id, sku, family, root_id, level, is_item,
                version, status, state, document, source_seq, created_seq, updated_seq)
            SELECT catalog_id, 'bulk-' || n, 'BULK-' || n, family, 'bulk-' || n, level, is_item,
                version, status, state, document, source_seq, created_seq, updated_seq
            FROM kickside_pim_product CROSS JOIN numbers WHERE catalog_id = $1 AND product_id = $2]], { h.id, seed }))
            local rows = assert(tx:query("SELECT COUNT(*) AS n FROM kickside_pim_product WHERE catalog_id = $1", { h.id }))
            test.eq(tonumber(rows[1].n), 440000)
            assert(tx:execute("UPDATE kickside_pim_attribute_usage SET products = 440000 WHERE catalog_id = $1", { h.id }))
            assert(tx:execute("UPDATE kickside_pim_catalog SET product_count = 440000, item_count = 440000 WHERE catalog_id = $1", { h.id }))
            assert(tx:commit())

            local patch = { aspects = { { namespace = "core", attributes = { { code = "name", type = TEXT, index = "key" } } } } }
            local start = clock.millis()
            local plan, err = h.call("plan_schema", { declaration = patch })
            local elapsed = clock.millis() - start

            local cleanup = assert(db:begin())
            assert(cleanup:execute("DELETE FROM kickside_pim_product WHERE catalog_id = $1 AND product_id <> $2", { h.id, seed }))
            assert(cleanup:execute("UPDATE kickside_pim_attribute_usage SET products = 1 WHERE catalog_id = $1", { h.id }))
            assert(cleanup:execute("UPDATE kickside_pim_catalog SET product_count = 1, item_count = 1 WHERE catalog_id = $1", { h.id }))
            assert(cleanup:commit())
            assert(db:release())
            assert(plan and not err, tostring(err))
            test.eq(plan.class, "semantic")
            test.is_true(elapsed < types.LIMITS.command_deadline_ms,
                "planning 440,000 products took " .. elapsed .. " ms")
        end)

        test.it("refuses an index that existing values cannot fit before appending", function()
            local h = fixture.catalog({ bare = true })
            change(h, { aspects = { { namespace = "core", attributes = { { code = "text", type = TEXT } } } } })
            test.eq(steps.one(h, { product = { sku = "P" }, create = {},
                set = { { attr = "core.text", value = string.rep("a", 257) } } }).outcome, "created")

            local patch = { aspects = { { namespace = "core", attributes = { { code = "text", type = TEXT, index = "key" } } } } }
            local before = head(h)
            local plan = assert(h.call("plan_schema", { declaration = patch }))
            local applied, err = h.call("apply_schema", { declaration = patch })
            test.is_nil(applied)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "migration_required")
            test.eq(plan.class, "refused")
            test.eq(plan.refused[1].code, "core.text")
            test.eq(head(h).as_of, before.as_of)
        end)

        test.it("checks every member of a stored list against a new key index", function()
            local h = fixture.catalog({ bare = true })
            change(h, { aspects = { { namespace = "core", attributes = { { code = "labels", type = TEXT, cardinality = "list" } } } } })
            test.eq(steps.one(h, { product = { sku = "P" }, create = {},
                set = { { attr = "core.labels", value = { "short", string.rep("a", 257) } } } }).outcome, "created")
            local patch: types.Declaration = { aspects = { { namespace = "core", attributes = {
                { code = "labels", type = TEXT, cardinality = "list", index = "key" },
            } } } }
            local previous = head(h).as_of
            local plan = assert(h.call("plan_schema", { declaration = patch }))
            test.eq(plan.class, "refused")
            test.eq(plan.refused[1].code, "core.labels")
            test.eq(head(h).as_of, previous)

            local limit = string.rep("a", 256)
            test.eq(steps.set(h, "P", "core.labels", { "short", limit }).outcome, "updated")
            change(h, patch)
            steps.rebuilt(h)
            test.eq(steps.count(h, { where = { field = "core.labels", op = "has", value = limit } }), 1)
        end)

        test.it("refuses a number index when a stored value is finer than its scale", function()
            local h = fixture.catalog({ bare = true })
            local number = "kickside.pim.types:number"
            change(h, { aspects = { { namespace = "core", attributes = {
                { code = "amount", type = number, config = { scale = 3 } },
            } } } })
            test.eq(steps.one(h, { product = { sku = "P" }, create = {},
                set = { { attr = "core.amount", value = "0.7405" } } }).outcome, "created")
            local patch: types.Declaration = { aspects = { { namespace = "core", attributes = {
                { code = "amount", type = number, index = "number", config = { scale = 3 } },
            } } } }
            local previous = head(h).as_of
            local plan = assert(h.call("plan_schema", { declaration = patch }))
            test.eq(plan.class, "refused")
            test.eq(plan.refused[1].code, "core.amount")
            local applied, err = h.call("apply_schema", { declaration = patch })
            test.is_nil(applied)
            test.eq(err:details().code, "migration_required")
            test.eq(head(h).as_of, previous)
        end)

        test.it("counts incompatible authored contexts across clear, trash and restore", function()
            local h = fixture.catalog({ bare = true })
            change(h, { dimensions = { { name = "locale", members = { "en", "de" } } },
                aspects = { { namespace = "core", attributes = { { code = "title", type = TEXT, scope = { "locale" } } } } } })
            local de = { locale = "de" }
            local too_long = string.rep("é", 129)
            local function create(sku: string): string
                local outcome = steps.one(h, { product = { sku = sku }, create = {},
                    set = {
                        { attr = "core.title", ctx = { locale = "en" }, value = "Compatible" },
                        { attr = "core.title", ctx = de, value = too_long },
                    } })
                test.eq(outcome.outcome, "created")
                return assert(outcome.product_id)
            end
            local first, second = create("A"), create("B")
            local patch: types.Declaration = { aspects = { { namespace = "core", attributes = {
                { code = "title", type = TEXT, scope = { "locale" }, index = "key", index_contexts = { { locale = "en" } } },
            } } } }
            local function planned(): string
                return assert(h.call("plan_schema", { declaration = patch })).class
            end
            test.eq(planned(), "refused")
            test.eq(steps.one(h, { product = { id = first }, expect_version = 1,
                clear = { { attr = "core.title", ctx = de } } }).outcome, "updated")
            test.eq(planned(), "refused")
            test.is_true(steps.one(h, { product = { id = second }, expect_version = 1, delete = true }).trashed)
            test.eq(planned(), "semantic")
            test.eq(steps.one(h, { product = { id = second }, expect_version = 2, restore = true }).outcome, "updated")
            test.eq(planned(), "refused")
            test.is_true(steps.one(h, { product = { id = second }, expect_version = 3, delete = true }).trashed)
            test.eq(change(h, patch).class, "semantic")
            test.eq(steps.one(h, { product = { id = second }, expect_version = 4, restore = true }).outcome, "invalid")
        end)


        test.it("keeps four new indexes unavailable through a second schema change until backfill", function()
            local h = fixture.catalog({ bare = true })
            change(h, { aspects = { { namespace = "core", attributes = {
                { code = "quantity", type = INTEGER },
                { code = "tags", type = TEXT, cardinality = "set" },
                { code = "name", type = TEXT },
            } } }, families = { { code = "stock", aspects = { "core" } } } })
            test.eq(steps.one(h, { product = { sku = "MATCH" }, create = { family = "stock" }, set = {
                { attr = "core.quantity", value = 7 }, { attr = "core.tags", value = { "outdoor", "summer" } },
                { attr = "core.name", value = "Ridgeline boot" },
            } }).outcome, "created")
            test.eq(steps.one(h, { product = { sku = "OTHER" }, create = { family = "stock" },
                set = { { attr = "core.quantity", value = 12 } } }).outcome, "created")
            local resume = pause_rebuild(h)
            change(h, { aspects = { { namespace = "core", attributes = {
                { code = "quantity", type = INTEGER, index = "number" },
                { code = "tags", type = TEXT, cardinality = "set", index = "key" },
                { code = "name", type = TEXT, index = "text" },
            } } }, families = { { code = "stock", aspects = { "core" },
                requirements = { { id = "web", require = { "core.name" } } } } } })

            local selectors: { types.QueryRequest } = {
                { where = { field = "core.quantity", op = "eq", value = 7 } },
                { sort = { field = "core.quantity" }, limit = 1 },
                { where = { field = "core.tags", op = "has", value = "outdoor" } },
                { ready = { set = "web", value = true } },
                { text = "ridgeline" },
            }
            local function pending()
                test.is_true(steps.query(h, {}).rebuilding)
                for _, request in ipairs(selectors) do expect_rebuilding(h, request) end
            end
            pending()
            change(h, { aspects = { { namespace = "core", attributes = {
                { code = "extra", type = TEXT, default = "new default" },
            } } } })
            pending()

            resume()
            for _, request in ipairs(selectors) do
                local rows = steps.query(h, request).items
                test.eq(#rows, 1)
                test.eq(rows[1].sku, "MATCH")
            end
        end)

        test.it("re-adopts the same check binding at its new described revision and rebuilds readiness", function()
            local h = fixture.catalog({ bare = true })
            local declaration: types.Declaration = { plugins = { { use = "app:rebuild_check_plugin" } },
                aspects = { { namespace = "core", attributes = { { code = "name", type = TEXT } } } },
                families = { { code = "apparel", aspects = { "core" }, requirements = { { id = "web" } },
                    checks = { { check = CHECK, reads = { "core.name" } } } },
                    { code = "other", aspects = { "core" }, requirements = { { id = "internal" } } } } }
            test.eq(change(h, declaration).generation, 2)
            test.eq(steps.one(h, { product = { sku = "SHIRT" }, create = { family = "apparel" } }).outcome, "created")
            test.eq(steps.one(h, { product = { sku = "OTHER" }, create = { family = "other" } }).outcome, "created")
            local function findings(): { types.Finding }
                local binding = assert(assert(contract.get("kickside.pim:family_check")):open(CHECK))
                return assert(binding:run({ config = {}, view = {},
                    product = { product_id = "p", sku = "SHIRT", family = "apparel", level = 0 } })).findings
            end
            test.eq(#findings(), 0)
            test.eq(#steps.query(h, { ready = { set = "web", value = true } }).items, 1)
            local resume = pause_rebuild(h)

            local run = assert(registry.get("app:rebuild_readiness_check_run"))
            local describe = assert(registry.get("app:rebuild_check_describe"))
            local changes = assert(registry.snapshot()):changes()
            local function update(change_set: registry.Changes, entry: registry.Entry, source: string)
                local data = {}
                for key, value in pairs(entry.data) do data[key] = value end
                data.source = source
                change_set:update({ id = tostring(entry.id), kind = entry.kind, meta = entry.meta, data = data })
            end
            update(changes, run, 'return { run = function() return { findings = { { code = "revised", message = "Revised check" } } } end }')
            update(changes, describe, (describe.data.source :: string):gsub("revision = 1", "revision = 2"))
            assert(not select(2, changes:apply()))

            local ok, err = pcall(function()
                test.eq(findings()[1].code, "revised")
                local request = { expected_generation = 2, declaration = declaration }
                local plan = assert(h.call("plan_schema", request))
                local combined = assert(h.call("plan_schema", { expected_generation = 2,
                    declaration = { families = declaration.families, vocabularies = { { code = "color" } } } }))
                test.eq(combined.class, "semantic")
                local applied = assert(h.call("apply_schema", request))
                test.eq(plan.class .. "/" .. applied.class, "semantic/semantic")
                test.eq(applied.generation, 3)
                expect_rebuilding(h, { ready = { set = "web", value = true } })
                expect_rebuilding(h, { ready = { set = "web", value = false } })
                test.eq(steps.query(h, { ready = { set = "internal", value = true } }).items[1].sku, "OTHER")
                test.is_nil(assert(steps.get(h, "SHIRT")).readiness.web)
                resume()
                steps.checked(h)
                test.eq(#steps.query(h, { ready = { set = "web", value = true } }).items, 0)
                test.eq(#steps.query(h, { ready = { set = "web", value = false } }).items, 1)
                local shirt = assert(steps.get(h, "SHIRT"))
                test.eq((shirt.readiness :: { [string]: { types.Finding } }).web[1].code, "revised")
                test.eq(change(h, declaration).class, "unchanged")
            end)
            local restore = assert(registry.snapshot()):changes()
            update(restore, run, run.data.source :: string)
            update(restore, describe, describe.data.source :: string)
            assert(not select(2, restore:apply()))
            assert(ok, tostring(err))
        end)
    end)
end

return { run = test.run_cases(define) }
