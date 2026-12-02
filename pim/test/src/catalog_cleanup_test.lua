-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local database_shape = require("database_shape")
local fixture = require("fixture")
local scoped = require("scoped")
local catalog_fixture = require("catalog_fixture")
local database = require("database")
local types = require("types")
local retention = require("retention")
local component = require("component")
local contract = require("contract")
local security = require("security")
local json = require("json")
local time = require("time")
local job_wait = require("job_wait")
local trash_fixture = require("trash_fixture")

local TABLES = { "asset", "creation", "receipt", "import_work", "import_map", "schema_work", "release_job", "change", "proposal",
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

        test.it("keeps a catalog registered until Core finishes its bounded delete pages", function()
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
            local item_table = catalog_fixture.catalog(h).item_table
            local before = counts(h.id)
            local partial, pending = h.call("deletable", {})
            if partial then test.is_false(partial.success) end
            local pending_details = assert(pending or (partial and partial.error)):details()
            test.is_true(pending_details.cleanup_pending)
            test.is_true(pending_details.needs_continue)
            test.eq(counts(h.id, item_table), before - 500, "one callback commits exactly one bounded page")
            test.eq(#assert(component.list_system({ component_ids = { h.id }, limit = 1 })), 1)
            test.eq(reports(h.id), 0, "a partial page has no deletion report")
            test.eq(catalog_fixture.count_rows("SELECT COUNT(*) AS n FROM kickside_pim_receipt WHERE catalog_id=$1", { h.id }),
                6, "the first page leaves receipts behind the generated rows")

            local deletion = assert(h.call("delete_component", {}))
            test.is_true(deletion.success)
            test.is_true(deletion.cleanup_pending)
            test.is_false(deletion.deleted)
            local job = job_wait.settled(assert(deletion.job_id), 30)
            test.eq(job.status, "done", tostring(job.last_error))
            test.eq(#assert(component.list_system({ component_ids = { h.id }, limit = 1 })), 0)
            test.eq(counts(h.id, item_table), 0, "Core finishes all catalog rows and drops its generated tables")
            test.eq(reports(h.id), 1, "the delete job produces one deletion report")

            local now = time.now():unix() + 2 * retention.DAY
            retention.drain(now, { maintenance_rows = 40, maintenance_catalogs = 2 })
            test.is_true(assert(other.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(other, victim)).state, "purged")
            retention.pass(now)
            test.eq(reports(h.id), 1, "a later pass does not duplicate the deletion report")
            local _, err = h.call("get_catalog", {})
            test.eq(assert(err):details().code, "catalog_not_found")
            test.eq(assert(other.call("get", { product = { sku = "RDG-moss-40" } })).product.product_id, live_product.product_id)
        end)

    end)

end
return { run = test.run_cases(define) }
