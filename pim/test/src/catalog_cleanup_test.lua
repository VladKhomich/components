-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local database_shape = require("database_shape")
local fixture = require("fixture")
local scoped = require("scoped")
local catalog_fixture = require("catalog_fixture")
local database = require("database")
local types = require("types")
local retention = require("retention")
local maintenance_repo = require("maintenance_repo")
local receipt_repo = require("receipt_repo")
local component = require("component")
local contract = require("contract")
local security = require("security")
local json = require("json")
local time = require("time")
local uuid = require("uuid")
local trash_fixture = require("trash_fixture")

local TABLES = { "cleanup", "asset", "creation", "receipt", "import_work", "import_map", "schema_work", "release_job", "change", "proposal",
    "publication", "publication_floor", "release", "attribute_usage", "unique_value", "ref", "product", "term", "generation", "merge", "catalog" }
local function counts(catalog_id: string, item_table: string?): integer
    local db = assert(database.open())
    local total = 0
    for _, name in ipairs(TABLES) do
        local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_pim_" .. name .. " WHERE catalog_id = $1", { catalog_id }))
        total = total + (tonumber(rows[1].n) :: integer)
    end
    local current, cerr = database.catalog(db, catalog_id)
    assert(not cerr, tostring(cerr))
    local base = item_table or current and current.item_table
    if base then
        for _, suffix in ipairs({ "_item", "_set", "_fts" }) do
            local name = base .. suffix
            local exists, err = database_shape.table_exists(db, db:type(), name)
            assert(not err, tostring(err))
            if exists then
                if not current then total = total + 1 end
                local rows = assert(db:query("SELECT COUNT(*) AS n FROM " .. name, {}))
                total = total + (tonumber(rows[1].n) :: integer)
            end
        end
    end
    db:release()
    return total
end
local function reports(catalog_id: string): integer
    local system = assert(component.list_system({ impl_ids = { "kickside.core.lifecycle:system_lifecycle" }, limit = 1 }))
    local thread = assert(system[1]).component_id
    local actor = assert(security.new_actor("system:lifecycle", { system = true, groups = { "system", "lifecycle" } }))
    local definition = assert(contract.get("kickside.core:threads"))
    local threads = assert(assert(definition:with_actor(actor)):open())
    local after, count = 1, 0
    for _ = 1, 20 do
        local page = assert(threads:list_events({ thread_id = thread, from_seq = after, ascending = true,
            event_type = "kickside.lifecycle.events:component.deleted", limit = 1000 }))
        for _, event in ipairs(page.events) do
            local body = type(event.body) == "string" and assert(json.decode(event.body)) or event.body
            if body.subject_id == catalog_id then count = count + 1 end
            after = event.seq + 1
        end
        if #page.events < 1000 then return count end
    end
    error("lifecycle reports exceeded the harness page bound")
end

local function define()
    test.describe("bounded catalog teardown", function()
        test.it("lists only live catalogs after normal Component deletion", function()
            local owner = scoped.member()
            local removing, live = scoped.catalog(owner), scoped.catalog(owner)
            catalog_fixture.delete(removing)
            local result = assert(live.call("list", { limit = 1 }))
            test.eq(#result.catalogs, 1)
            test.eq(result.catalogs[1].catalog_id, live.id)
            test.is_nil(result.after)
        end)

        test.it("refuses Component deletion without DELETE access", function()
            for _, mask in ipairs({ 1, 11 }) do
                local owner, caller = scoped.member(), scoped.member()
                local h = scoped.catalog(owner)
                assert(h.call("grant", { subject_id = caller.id, mask = mask }))
                local before = counts(h.id)
                local out, err = caller.call("delete_component", {}, h.id)
                local after = counts(h.id)
                if out then
                    test.is_false(out.success)
                    test.not_nil(out.error)
                else
                    test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
                end
                test.eq(after, before)
            end
        end)

        test.it("unregisters a multi-page catalog teardown without affecting another catalog", function()
            local h, other = fixture.catalog(), fixture.catalog()
            fixture.boot(h)
            fixture.boot(other)
            local release = assert(h.call("release", { items = {
                { product = { sku = "RDG-moss-40" }, expect_version = 1, channels = { "web" } },
            } })).outcomes[1]
            test.eq(release.outcome, "released")
            local proposal = assert(h.call("propose", { items = {
                { product = { sku = "RDG" }, set = { { attr = "core.care", value = "Pending" } } },
            } }))
            test.not_nil(proposal.proposal_id)
            for page = 1, 6 do
                local items: { types.ApplyItem } = {}
                for i = 1, 100 do
                    items[i] = { product = { sku = "cleanup-" .. page .. "-" .. i }, create = {} }
                end
                local applied = assert(h.call("apply", { items = items, idempotency = { namespace = "cleanup", key = tostring(page) } }))
                test.eq(#applied.outcomes, #items)
                for _, outcome in ipairs(applied.outcomes) do test.eq(outcome.outcome, "created") end
            end
            local live_product = assert(other.call("get", { product = { sku = "RDG-moss-40" } })).product
            assert(other.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
            local victim = trash_fixture.trash(other, "RDG-moss-41")
            local adopted, missing = h.call("adopt_asset", { upload_id = uuid.v4() })
            test.is_nil(adopted)
            test.eq(assert(missing):details().code, "upload_not_found")
            local item_table = catalog_fixture.catalog(h).item_table
            local before = counts(h.id)
            catalog_fixture.delete(h)
            test.eq(#assert(h.call("catalog_registrations", {})), 0, "Core unregisters the component while cleanup is queued")
            test.eq(counts(h.id, item_table), before + 1, "the lease holds the queued cleanup for the explicit sweep")
            test.eq(reports(h.id), 0, "a queued teardown has no deletion report")
            local after_delete = assert(database.with_db(function(db, dialect)
                return maintenance_repo.catalogs(db, dialect, { catalog_id = h.id, inclusive = 1, product_after = "" }, 1)
            end))
            test.eq(after_delete[1].catalog_id, h.id)
            test.eq(tonumber(after_delete[1].teardown), 1, "the catalog scan identifies the teardown key")
            local function receipts()
                return catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_receipt WHERE catalog_id=$1", { h.id })
            end
            test.eq(receipts(), 6, "the initial teardown page leaves receipts behind the generated rows")
            local expiry = assert(database.with_db(function(db)
                local rows = assert(db:query("SELECT MAX(expires_at) AS expires_at FROM kickside_pim_receipt WHERE catalog_id=$1", { h.id }))
                return rows[1].expires_at, nil
            end))
            local at = assert(time.parse(time.RFC3339, expiry)):unix() + 1
            assert(database.with_tx("expire receipts of unregistered catalog", function(tx)
                return receipt_repo.expire_orphans(tx, 5000, retention.at(at))
            end))
            test.eq(receipts(), 0)

            local now = time.now():unix() + 2 * retention.DAY
            local budget = { maintenance_rows = 20, maintenance_catalogs = 1 }
            local function position()
                return assert(database.with_db(function(db) return maintenance_repo.position(db) end))
            end
            local alternated = false
            for _ = 1, 300 do
                local pass = retention.pass(now, budget)
                test.is_true(pass.deleted <= 20)
                test.is_true(pass.catalogs <= 1)
                local current = position()
                if current.cleanup_turn == 1 and current.catalog_id ~= "" then
                    local queue = assert(database.with_db(function(db) return maintenance_repo.cleanup_page(db, 1) end))
                    local before_cleanup = counts(h.id, item_table)
                    local cleanup = retention.pass(now, budget)
                    test.is_true(cleanup.catalogs <= 1)
                    test.is_true(cleanup.deleted <= 20)
                    if queue[1] and queue[1].catalog_id == h.id and counts(h.id, item_table) < before_cleanup then
                        test.eq(cleanup.catalogs, 1, "a progressing teardown consumes one catalog visit")
                        test.eq(position().catalog_id, current.catalog_id, "cleanup keeps the active checkpoint")
                        alternated = true
                        break
                    end
                end
            end
            test.is_true(alternated, "one-visit passes alternate an active checkpoint with cleanup")
            retention.drain(now, { maintenance_rows = 40, maintenance_catalogs = 2 })
            test.is_true(assert(other.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(other, victim)).state, "purged")
            test.eq(counts(h.id, item_table), 0)
            test.eq(reports(h.id), 1, "the full drain produces one deletion report")
            retention.pass(now)
            test.eq(reports(h.id), 1, "a later pass does not duplicate the deletion report")
            local _, err = h.call("get_catalog", {})
            test.eq(assert(err):details().code, "catalog_not_found")
            test.eq(assert(other.call("get", { product = { sku = "RDG-moss-40" } })).product.product_id, live_product.product_id)
        end)

        test.it("orders cleanup attempts by the supplied sweep instant", function()
            local now = time.now():unix()
            retention.drain(now)
            local first, second = fixture.catalog({ bare = true }), fixture.catalog({ bare = true })
            if first.id > second.id then first, second = second, first end
            for _, h in ipairs({ first, second }) do
                local _, missing = h.call("adopt_asset", { upload_id = uuid.v4() })
                test.eq(assert(missing):details().code, "upload_not_found")
                catalog_fixture.delete(h)
            end

            local function head()
                local queue = assert(database.with_db(function(db) return maintenance_repo.cleanup_page(db, 1) end))
                return assert(queue[1]).catalog_id
            end
            local budget = { maintenance_catalogs = 2 }
            test.eq(head(), first.id, "unattempted teardown keys sort by catalog ID")
            retention.pass(now + 60, budget)
            test.eq(head(), second.id, "the unattempted teardown key comes first")
            retention.pass(now - retention.DAY, budget)
            local next_id = head()
            retention.drain(now + 3600)
            test.eq(next_id, second.id, "the earlier supplied attempt comes first")
        end)

    end)

end
return { run = test.run_cases(define) }
