-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local retention = require("retention")
local database = require("database")
local catalog_repo = require("catalog_repo")
local maintenance_repo = require("maintenance_repo")
local time = require("time")

local DAY = retention.DAY

local function archive(h, class, now, limit, cursor)
    return assert(database.with_tx("archive " .. class, function(tx, dialect)
        local catalog = assert(catalog_repo.get(tx, h.id, dialect))
        return maintenance_repo.archive_page(tx, catalog, class, retention.at(now), limit, cursor, {})
    end))
end

local function release(h, sku)
    local product = assert(steps.get(h, sku)).product
    local result = assert(h.call("release", { items = {
        { product = { id = product.product_id }, expect_version = product.version, channels = { "web" } },
    } })).outcomes[1]
    test.eq(result.outcome, "released")
    return assert(result.release_id)
end

local function release_fixture()
    local h = fixture.catalog({ bare = true })
    assert(h.call("apply_schema", { declaration = {
        policy = { audit_days = 1 },
        channels = { { id = "web", requirements = {} } },
        aspects = { { namespace = "item", attributes = { { code = "note", type = "kickside.pim.types:text" } } } },
    } }))
    for _, sku in ipairs({ "keepers", "superseded" }) do
        test.eq(steps.one(h, { product = { sku = sku }, create = {},
            set = { { attr = "item.note", value = "original" } } }).outcome, "created")
    end
    local protected = release(h, "keepers")
    local superseded = release(h, "superseded")
    test.eq(steps.set(h, "superseded", "item.note", "updated").outcome, "updated")
    local current = release(h, "superseded")
    assert(h.call("apply_schema", { declaration = { policy = { audit_days = 1, proposal_count = 11 } } }))
    return { handle = h, protected = protected, superseded = superseded, current = current }
end

local function check_releases(f)
    local function get(id)
        return f.handle.call("get_release", { release_id = id })
    end
    local removed, err = get(f.superseded)
    test.is_nil(removed)
    test.eq(assert(err):details().code, "release_not_found")
    test.eq(assert(get(f.protected)).release.release_id, f.protected)
    test.eq(assert(get(f.current)).release.release_id, f.current)
end

local function define()
    test.describe("archive and proposal retention", function()
        test.it("seeks past a protected release and keeps its generation", function()
            local f = release_fixture()
            local h = f.handle
            local now = time.now():unix()
            test.eq(archive(h, "release", now - DAY, 1).spent, 0)
            local cutoff = now + DAY
            local first = archive(h, "release", cutoff, 1)
            test.eq(first.spent, 1)
            test.eq(first.removed, 0)
            test.not_nil(first.cursor)
            local second = archive(h, "release", cutoff, 1, first.cursor)
            test.eq(second.spent, 1)
            test.eq(second.removed, 1)
            local last = archive(h, "release", cutoff, 2, second.cursor)
            test.eq(last.spent, 1)
            test.eq(last.removed, 0)
            test.is_nil(last.cursor)
            check_releases(f)

            local protected = assert(h.call("get_release", { release_id = f.protected })).release.generation
            local live = assert(h.call("get_schema", {})).generation
            local pruned = archive(h, "generation", cutoff, 20)
            test.is_true(pruned.removed > 0)
            local generations = assert(database.with_db(function(db)
                return db:query("SELECT generation FROM kickside_pim_generation WHERE catalog_id=$1 ORDER BY generation", { h.id })
            end))
            test.eq(#generations, 2)
            test.eq(tonumber(generations[1].generation), protected)
            test.eq(tonumber(generations[2].generation), live)
        end)

        test.it("revisits an expired parent after removing its protecting child", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { audit_days = 1 } } }))
            test.is_true(assert(h.call("apply", { items = {
                { term = { vocabulary = "categories", code = "a-parent" }, labels = { en = "Parent" } },
                { term = { vocabulary = "categories", code = "z-child" }, labels = { en = "Child" }, parent = "a-parent" },
                { term = { vocabulary = "categories", code = "z-child" }, retired = true },
                { term = { vocabulary = "categories", code = "a-parent" }, retired = true },
            } })).applied)
            local now = time.now():unix()
            test.eq(archive(h, "term", now - DAY, 2).spent, 0)
            local function rows()
                return assert(database.with_db(function(db)
                    return db:query("SELECT code FROM kickside_pim_term WHERE catalog_id=$1 AND retired=1 ORDER BY code", { h.id })
                end))
            end
            test.eq(#rows(), 2)
            local cutoff = now + DAY
            local parent = archive(h, "term", cutoff, 1)
            test.eq(parent.spent, 1)
            test.eq(parent.removed, 0)
            test.eq(assert(parent.cursor).keys[2], "a-parent")
            local child = archive(h, "term", cutoff, 1, parent.cursor)
            test.eq(child.removed, 1)
            test.eq(rows()[1].code, "a-parent")
            retention.drain(now + 2 * DAY)
            test.eq(#rows(), 0)
        end)

        test.it("expires proposals after seven days and deletes only the selected page", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { proposal_days = 7, proposal_count = 2 } } }))
            test.eq(steps.one(h, { product = { sku = "PROPOSE" }, create = {} }).outcome, "created")
            local function propose(value)
                return h.call("propose", { items = { { product = { sku = "PROPOSE" }, set = { { attr = "core.care", value = value } } } } })
            end
            local a, b = assert(propose("first")), assert(propose("second"))
            local _, excess = propose("third")
            test.eq(assert(excess):details().code, "proposal_limit")
            local now = time.now():unix()
            retention.drain(now + 6 * DAY)
            test.eq(#assert(h.call("list_proposals", {})).proposals, 2)
            local function prune(before)
                return assert(database.with_tx("prune proposals", function(tx)
                    return maintenance_repo.prune_class(tx, h.id, "proposal", retention.at(before), 1)
                end))
            end
            test.eq(prune(now - DAY).removed, 0)
            local page = prune(now + DAY)
            test.eq(page.removed, 1)
            test.is_true(page.more)
            local kept = assert(h.call("list_proposals", {})).proposals
            test.eq(#kept, 1)
            test.is_true(kept[1].proposal_id == a.proposal_id or kept[1].proposal_id == b.proposal_id)
            retention.drain(now + 8 * DAY)
            test.eq(#assert(h.call("list_proposals", {})).proposals, 0)
            test.not_nil(assert(propose("third")).proposal_id)
        end)

        test.it("completes protected archive pages across eleven catalogs", function()
            local catalogs = {}
            for i = 1, 11 do catalogs[i] = release_fixture() end
            local now = time.now():unix() + 2 * DAY
            retention.drain(now, { maintenance_rows = 20, maintenance_catalogs = 10 })
            for _, f in ipairs(catalogs) do check_releases(f) end
        end)
    end)
end

return { run = test.run_cases(define) }
