-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local contract = require("contract")
local component = require("component")
local security = require("security")
local test = require("test")
local database_shape = require("database_shape")
local fixture = require("fixture")
local scoped = require("scoped")
local catalog_fixture = require("catalog_fixture")
local database = require("database")
local types = require("types")

local TABLES = { "creation", "receipt", "import_work", "import_map", "schema_work", "release_job", "change", "proposal",
    "publication", "publication_floor", "release", "attribute_usage", "unique_value", "ref", "product", "term", "generation", "merge", "catalog" }
local function counts(catalog_id: string): integer
    local db = assert(database.open())
    local total = 0
    for _, name in ipairs(TABLES) do
        local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_pim_" .. name .. " WHERE catalog_id = $1", { catalog_id }))
        total = total + (tonumber(rows[1].n) :: integer)
    end
    local current, cerr = database.catalog(db, catalog_id)
    assert(not cerr, tostring(cerr))
    if current then
        for _, suffix in ipairs({ "_item", "_set", "_fts" }) do
            local name = current.item_table .. suffix
            local exists, err = database_shape.table_exists(db, db:type(), name)
            assert(not err, tostring(err))
            if exists then
                local rows = assert(db:query("SELECT COUNT(*) AS n FROM " .. name, {}))
                total = total + (tonumber(rows[1].n) :: integer)
            end
        end
    end
    db:release()
    return total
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

        test.it("unregisters a large catalog and resumes cleanup in bounded owner invocations before reporting deletion", function()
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
            local db = assert(database.open())
            local current = assert(database.catalog(db, h.id))
            assert(db:release())
            for page = 1, 6 do
                local items: { types.ApplyItem } = {}
                for i = 1, 100 do
                    items[i] = { product = { sku = "cleanup-" .. page .. "-" .. i }, create = {} }
                end
                local applied = assert(h.call("apply", { items = items, idempotency = { namespace = "cleanup", key = tostring(page) } }))
                test.eq(#applied.outcomes, #items)
                for _, outcome in ipairs(applied.outcomes) do test.eq(outcome.outcome, "created") end
            end
            local class = "kickside.core.lifecycle:system_lifecycle"
            local lifecycle = assert(component.list_system({ impl_ids = { class }, limit = 1 }))
            local definition = assert(contract.get("kickside.core:threads"))
            local actor = security.new_actor("system:lifecycle", {})
            local threads = assert(assert(definition:with_actor(actor)):open())
            local event_type = "kickside.lifecycle.events:component.deleted"
            local reported_seq
            local function check_report(expected: boolean)
                local out = assert(threads:find_event_by_external({
                    thread_id = assert(lifecycle[1]).component_id, event_type = event_type,
                    external_source = "lifecycle", external_id = event_type .. ":" .. h.id, external_version = "1",
                }))
                if expected then
                    local seq = assert(out.event).seq
                    if reported_seq then test.eq(seq, reported_seq) end
                    reported_seq = seq
                else
                    test.is_nil(out.event)
                end
            end
            local keep = counts(other.id)
            local before = counts(h.id)
            catalog_fixture.delete(h)
            test.eq(#assert(h.call("catalog_registrations", {})), 0, "Core unregisters the component after the first page")
            local after = counts(h.id)
            test.is_true(before - after <= 500, "deletable row budget")
            test.is_true(after < before)
            test.is_true(after > 0)
            check_report(false)
            before = after
            for _ = 1, (before+49)//50+20 do
                local out, err = funcs.call("kickside.pim.jobs:owner", {})
                test.is_nil(err, tostring(err))
                local after = counts(h.id)
                test.is_true(out.success, tostring(out.error))
                test.is_true(before - after <= 50, "one teardown catalog receives at most 50 rows per owner pass")
                if after == 0 then break end
                test.is_true(out.needs_continue)
                check_report(false)
                test.is_true(after < before)
                before = after
            end
            test.eq(counts(h.id), 0)
            local verify = assert(database.open())
            for _, name in ipairs(TABLES) do
                local rows = assert(verify:query("SELECT COUNT(*) AS n FROM kickside_pim_" .. name .. " WHERE catalog_id = $1", { h.id }))
                test.eq(tonumber(rows[1].n), 0, name)
            end
            for _, suffix in ipairs({ "_item", "_set", "_fts" }) do
                local exists, err = database_shape.table_exists(verify, verify:type(), current.item_table .. suffix)
                test.is_nil(err, tostring(err))
                test.is_false(exists, current.item_table .. suffix)
            end
            assert(verify:release())
            check_report(true)
            local again, aerr = funcs.call("kickside.pim.jobs:owner", {})
            test.is_nil(aerr, tostring(aerr))
            test.is_true(again.success, tostring(again.error))
            check_report(true)
            test.eq(counts(other.id), keep)
        end)

    end)

end
return { run = test.run_cases(define) }
