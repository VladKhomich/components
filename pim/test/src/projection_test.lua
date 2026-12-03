-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Projection bounds, counters, descendant stamping and the rebuild slot: the
-- fold keeps catalog counters exact, stamps every product whose resolved view a
-- model edit changes, stops at its row budget, and a failed rebuild parks
-- until the rebuild method wakes it.
local test = require("test")
local json = require("json")
local fixture = require("fixture")
local funcs = require("funcs")
local security = require("security")
local actors = require("actors")
local time = require("time")
local jobs = require("jobs")
local registry = require("registry")
local job_wait = require("job_wait")
local faults = require("faults")
local steps = require("steps")
local uuid = require("uuid")
local database = require("database")
local narrow = require("narrow")
local types = require("types")

local catalog_fixture = require("catalog_fixture")
local catalog = catalog_fixture.catalog

local function trash(h: fixture.Handle, sku: string): string
    local p = h.call("get", { product = { sku = sku } }).product
    local out = h.call("apply", { items = { { product = { sku = sku }, expect_version = p.version, delete = true } } })
    assert(out.outcomes[1].trashed == true, out.outcomes[1].outcome)
    return p.product_id
end

local function settle(h: fixture.Handle)
    local settled, err = h.call("settle", {})
    assert(not err and settled.done == true, tostring(err))
end

local function define()
    test.describe("generated layout errors", function()
        local projection = "kickside.pim.persist:projection"
        local original
        test.before_each(function()
            original = assert(registry.get(projection))
            local data = {}
            for key, value in pairs(original.data) do data[key] = value end
            local source, replaced = (data.source :: string):gsub("return M%s*$", [[
                local run = M.run
                function M.run(input)
                    local returned, result, err = pcall(run, input)
                    if not returned then
                        return nil, errors.new({ kind = errors.INTERNAL, message = "projection raised an error",
                            details = { code = "projection_raised" } })
                    end
                    return result, err
                end
                return M
            ]])
            test.eq(replaced, 1)
            data.source = source
            local changes = assert(registry.snapshot()):changes()
            changes:update({ id = projection, kind = original.kind, meta = original.meta, data = data })
            assert(not select(2, changes:apply()))
        end)
        test.after_each(function()
            local changes = assert(registry.snapshot()):changes()
            changes:update({ id = projection, kind = original.kind, meta = original.meta, data = original.data })
            assert(not select(2, changes:apply()))
        end)

        local function project_layout(h: fixture.Handle, c: types.CatalogState)
            local compiled = c.compiled
            compiled.layout.columns[1] = { column = "invalid-column", ctx = "", kind = "text", attribute_id = 1 }
            local seq = c.applied_seq + 1
            return funcs.call(projection, {
                thread_id = h.id, range = { from_seq = seq, to_seq = seq },
                events = { { seq = seq, type = "kickside.pim.events:schema.applied",
                    body = { generation = c.generation + 1, declaration = {}, compiled = compiled, class = "semantic" } } },
            })
        end

        test.it("returns native errors for an invalid stored table base", function()
            local h = fixture.catalog({ bare = true })
            local c = catalog(h)
            local db = assert(database.open())
            local update = "UPDATE kickside_pim_catalog SET item_table = $1 WHERE catalog_id = $2"
            for _, base in ipairs({ "wrong_prefix", "kickside_pim_bad-name" }) do
                assert(db:execute(update, { base, h.id }))
                local result, err = h.call("query", {})
                local projected, projection_err = project_layout(h, c)
                assert(db:execute(update, { c.item_table, h.id }))
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.INTERNAL)
                test.eq(err:details().code, "internal")
                test.is_nil(projected)
                test.eq(assert(projection_err):kind(), errors.INTERNAL)
                test.eq(projection_err:details().code, "internal")
            end
            db:release()
        end)

        test.it("returns a native projection error and preserves the live tables for an invalid column", function()
            local h = fixture.catalog({ bare = true })
            local c = catalog(h)
            local result, err = project_layout(h, c)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INTERNAL)
            test.eq(err:details().code, "internal")
            test.eq(assert(h.call("query", {})).generation, c.generation)
        end)

        test.it("returns a native error when the stored base would produce a 64-byte item table name", function()
            local h = fixture.catalog({ bare = true })
            local c = catalog(h)
            local db = assert(database.open())
            local update = "UPDATE kickside_pim_catalog SET item_table = $1 WHERE catalog_id = $2"
            local base = "kickside_pim_" .. string.rep("a", 46)
            assert(db:execute(update, { base, h.id }))
            local result, err = h.call("query", {})
            assert(db:execute(update, { c.item_table, h.id }))
            db:release()
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INTERNAL)
            test.eq(err:details().code, "internal")
        end)

        test.it("returns a native projection error for an invalid system index column name", function()
            local h = fixture.catalog({ bare = true })
            local c = catalog(h)
            local id = "kickside.pim.persist:layout"
            local entry = assert(registry.get(id))
            local data = {}
            for key, value in pairs(entry.data) do data[key] = value end
            local source, replaced = (data.source :: string):gsub('(local INDEXES[^\n]-)"root_id"', '%1"root-id"', 1)
            test.eq(replaced, 1)
            data.source = source
            local change = assert(registry.snapshot()):changes()
            change:update({ id = id, kind = entry.kind, meta = entry.meta, data = data })
            assert(not select(2, change:apply()))

            local compiled = c.compiled
            compiled.layout.columns[1] = { column = "test_column", ctx = "", kind = "text", attribute_id = 1 }
            local seq = c.applied_seq + 1
            local result, err = funcs.call(projection, {
                thread_id = h.id, range = { from_seq = seq, to_seq = seq },
                events = { { seq = seq, type = "kickside.pim.events:schema.applied",
                    body = { generation = c.generation + 1, declaration = {}, compiled = compiled, class = "semantic" } } },
            })
            local restore = assert(registry.snapshot()):changes()
            restore:update({ id = id, kind = entry.kind, meta = entry.meta, data = entry.data })
            assert(not select(2, restore:apply()))
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INTERNAL)
            test.eq(err:details().code, "internal")
            test.eq(err:message(), "fold of event " .. seq .. " failed: invalid generated identifier: root-id")
        end)
    end)

    test.describe("projection job notification", function()
        test.it("returns a failed Jobs nudge even when the fold replays", function()
            local h = fixture.catalog()
            local position = catalog(h).applied_seq
            local id = "kickside.core.jobs:nudge_workers"
            local original = assert(registry.get(id))
            local data = {}
            for key, value in pairs(original.data) do data[key] = value end
            data.source = [[return { run = function()
                return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
                    message = "fixture refused Jobs nudge", details = { code = "fixture_nudge_failed" } })
            end }]]
            local change = assert(registry.snapshot()):changes()
            change:update({ id = id, kind = original.kind, meta = original.meta, data = data })
            assert(not select(2, change:apply()))
            local input = { thread_id = h.id, range = { from_seq = position, to_seq = position }, events = {} }
            local ok, err = pcall(function()
                local out, refused = funcs.call("kickside.pim.persist:projection", input)
                test.is_nil(out)
                test.eq(assert(refused):kind(), errors.UNAVAILABLE)
                test.is_true(refused:retryable())
                test.eq(refused:details().code, "fixture_nudge_failed")
            end)
            local restore = assert(registry.snapshot()):changes()
            restore:update({ id = id, kind = original.kind, meta = original.meta, data = original.data })
            assert(not select(2, restore:apply()))
            assert(ok, tostring(err))
            local replay = assert(funcs.call("kickside.pim.persist:projection", input))
            test.eq(replay.last_seq, position)
        end)
    end)

    test.describe("rebuild completion", function()
        test.it("folds one completion fact and publishes ready metadata from the projection hook", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local await_rebuild = fixture.hold_deferred_settings(h.id)
            local schema = assert(h.call("apply_schema", { declaration = { aspects = { { namespace = "core", attributes = {
                { code = "care", type = "kickside.pim.types:text", default = "Wipe clean.", index = "key" },
            } } } } }))
            local resume = await_rebuild()
            local id = "kickside.pim.binding:publish_meta"
            local original = assert(registry.get(id))
            local data = {}
            for key, value in pairs(original.data) do data[key] = value end
            local source, injected = (data.source :: string):gsub("local catalog_id = input.thread_id", [[
                if input.projection_only then
                    return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false,
                        message = "fixture refuses direct rebuild metadata" })
                end
                local catalog_id = input.thread_id
            ]], 1)
            test.eq(injected, 1)
            data.source = source
            local changes = assert(registry.snapshot()):changes()
            changes:update({ id = id, kind = original.kind, meta = original.meta, data = data })
            assert(not select(2, changes:apply()))
            resume()
            local ok, err = pcall(function()
                local queued = assert(jobs.list_owner_jobs({ kind = "component", id = h.id },
                    { job_type = "kickside.pim.jobs:rebuild" }, 1))
                local settled = job_wait.settled(assert(queued[1]).id, 10, true)
                test.eq(settled.status, "pending")
                test.is_nil(settled.scheduled_at)
                test.is_nil(settled.last_error)
                local completed = 0
                for _, event in ipairs(fixture.events(h)) do
                    if event.type == "kickside.pim.events:rebuild.completed" then
                        test.eq(event.body.rebuild_seq, schema.seq)
                        completed = completed + 1
                    end
                end
                test.eq(completed, 1)
                local meta = assert(h.call("component_meta", {}))
                test.eq(meta.status, "ready")
            end)
            local restore = assert(registry.snapshot()):changes()
            restore:update({ id = id, kind = original.kind, meta = original.meta, data = original.data })
            assert(not select(2, restore:apply()))
            assert(ok, tostring(err))
        end)
    end)

    test.describe("catalog counters", function()
        test.it("track live products, items and trash through every state change", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local c = catalog(h)
            test.eq(c.product_count, 9)
            test.eq(c.item_count, 6)
            test.eq(c.trashed_count, 0)
            local id = trash(h, "RDG-moss-40")
            c = catalog(h)
            test.eq(c.product_count, 8)
            test.eq(c.item_count, 5)
            test.eq(c.trashed_count, 1)
            local db = assert(database.open())
            local p = assert(database.product(db, h.id, id))
            db:release()
            h.call("apply", { items = { { product = { id = id }, expect_version = p.version, restore = true } } })
            c = catalog(h)
            test.eq(c.product_count, 9)
            test.eq(c.item_count, 6)
            test.eq(c.trashed_count, 0)
            trash(h, "RDG-moss-41")
            settle(h)
            c = catalog(h)
            test.eq(c.product_count, 8)
            test.eq(c.trashed_count, 1)
        end)
    end)

    test.describe("attribute usage", function()
        test.it("counts products holding a set or cleared cell through every state change", function()
            local h = fixture.catalog()
            local made = h.call("apply", { items = { { product = { sku = "SOLO" }, create = { family = "generic" } } } })
            local id = made.outcomes[1].product_id
            local attr = (catalog(h).compiled.attributes["marketing.tagline"] :: types.Attribute).id
            local function used(): integer
                local db = assert(database.open())
                local usage = assert(db:query("SELECT products FROM kickside_pim_attribute_usage WHERE catalog_id = $1 AND attribute_id = $2", { h.id, attr }))
                db:release()
                return usage[1] and assert(tonumber(usage[1].products)) or 0
            end
            local function rescope(): string
                local plan, err = h.call("plan_schema", { declaration = { aspects = { { namespace = "marketing", attributes = {
                    { code = "tagline", type = "kickside.pim.types:text", scope = { "locale" } } } } } } })
                test.is_nil(err)
                return plan.class
            end
            local function apply(item: { [string]: unknown }): types.Outcome
                local db = assert(database.open())
                local p = assert(database.product(db, h.id, id))
                db:release()
                item.product = { id = id }
                item.expect_version = p.version
                return h.call("apply", { items = { item } }).outcomes[1]
            end
            local ctx = { channel = "web", locale = "en" }
            test.eq(apply({ clear = { { attr = "marketing.tagline", ctx = ctx } } }).outcome, "updated")
            test.eq(used(), 1)
            test.eq(rescope(), "refused")
            test.eq(apply({ unset = { { attr = "marketing.tagline", ctx = ctx } } }).outcome, "updated")
            test.eq(used(), 0)
            test.eq(rescope(), "additive")
            test.eq(apply({ set = { { attr = "marketing.tagline", ctx = ctx, value = "Go" } } }).outcome, "updated")
            test.eq(used(), 1)
            test.eq(apply({ delete = true }).outcome, "updated")
            test.eq(used(), 0)
            test.eq(apply({ restore = true }).outcome, "updated")
            test.eq(used(), 1)
        end)
    end)

    test.describe("descendant stamping", function()
        test.it("stamps every descendant whose resolved view a model edit changes", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local root = h.call("get", { product = { sku = "RDG" } }).product
            local out = h.call("apply", { items = { { product = { sku = "RDG" }, expect_version = root.version,
                set = { { attr = "core.name", ctx = { locale = "en" }, value = "Ridgeline trail boot" } } } } })
            local seq = out.seq
            local db = assert(database.open())
            local rows = assert(db:query("SELECT updated_seq FROM kickside_pim_product WHERE catalog_id = $1 AND root_id = $2 AND product_id <> $3",
                { h.id, root.product_id, root.product_id }))
            db:release()
            test.eq(#rows, 8)
            for _, r in ipairs(rows) do test.eq(narrow.int(r.updated_seq), seq) end
        end)
    end)

    test.describe("rebuild slot", function()
        test.it("parks a failed rebuild, keeps reads rebuilding, and resumes when woken", function()
            local h = fixture.catalog()
            fixture.boot(h)
            faults.arm(h.id, "refuse_deferred_settings")
            local out, err = h.call("apply_schema", { declaration = { aspects = { { namespace = "core", attributes = {
                { code = "care", type = "kickside.pim.types:text", default = "Wipe clean.", index = "key" } } } } } })
            test.is_nil(err)
            test.eq(out.class, "semantic")
            local queued = assert(jobs.list_owner_jobs({ kind = "component", id = h.id },
                { job_type = "kickside.pim.jobs:rebuild" }, 1))
            local parked = job_wait.settled(assert(queued[1]).id, 10, true)
            test.eq(parked.status, "pending")
            test.is_nil(parked.scheduled_at)
            test.eq(parked.execution_seq, 1)
            test.not_nil(tostring(parked.last_error):find("fixture refuses deferred settings", 1, true))
            test.is_true(h.call("query", {}).rebuilding)
            test.eq(assert(h.call("get_catalog", {})).status, "rebuilding")
            for _, request in ipairs({
                { where = { field = "core.care", op = "eq", value = "Wipe clean." } },
                { where = { ["or"] = { { field = "core.size", op = "eq", value = 40 },
                    { ["not"] = { field = "core.care", op = "is_null", value = true } } } } },
                { sort = { field = "core.care" } },
            } :: { { [string]: unknown } }) do
                local _, unready = h.call("query", request)
                test.not_nil(unready)
                test.eq((unready :: error):kind(), errors.UNAVAILABLE)
            end
            local woke = assert(h.call("rebuild", {}))
            test.is_true(woke.rebuilding)
            steps.rebuilt(h)
            test.eq(#h.call("query", { where = { field = "core.care", op = "eq", value = "Wipe clean." } }).items, 6)
        end)
    end)
end

return { run = test.run_cases(define) }
