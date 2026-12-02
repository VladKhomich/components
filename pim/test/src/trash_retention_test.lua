-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local catalog_fixture = require("catalog_fixture")
local steps = require("steps")
local trash_fixture = require("trash_fixture")
local retention = require("retention")
local database = require("database")
local product_repo = require("product_repo")
local maintenance_repo = require("maintenance_repo")
local history = require("history")
local faults = require("faults")
local json = require("json")
local time = require("time")
local funcs = require("funcs")
local process = require("process")
local channel = require("channel")

local DAY = retention.DAY

local function hold_purge(h, now)
    local topic = "restore_during_purge:" .. h.id
    local appending = assert(process.listen(topic))
    faults.arm(h.id, "restore_during_purge", nil, { pid = tostring(process.pid()), topic = topic })
    local pass = assert(funcs.new():async("app:retention_pass", { now = now }))
    local response = pass:response()
    local timeout = time.after("30s")
    local selected = channel.select({ appending:case_receive(), response:case_receive(), timeout:case_receive() })
    while selected.channel == response do
        local payload, err = pass:result()
        local out = assert(payload, tostring(err)):data()
        assert(out.needs_continue, "retention completed without attempting the purge")
        pass = assert(funcs.new():async("app:retention_pass", { now = now, cursor = out.cursor }))
        response = pass:response()
        selected = channel.select({ appending:case_receive(), response:case_receive(), timeout:case_receive() })
    end
    process.unlisten(appending)
    assert(selected.channel == appending, "retention did not attempt the purge")
    return function()
        assert(process.send(selected.value, topic, true))
        local resumed = channel.select({ response:case_receive(), time.after("10s"):case_receive() })
        assert(resumed.channel == response, "the sweep did not return")
        local payload, err = pass:result()
        return assert(payload, tostring(err)):data()
    end
end

local function define()
    test.describe("trash retention", function()
        test.it("selects trash strictly before its cutoff and leaves live products alone", function()
            local h = fixture.catalog()
            assert(h.call("apply", { items = {
                { product = { sku = "victim" }, create = {} },
                { product = { sku = "live" }, create = {} },
            } }))
            local id = trash_fixture.trash(h, "victim")
            local trashed = assert(trash_fixture.product(h, id))
            local at = assert(time.parse(time.RFC3339, trashed.state_at)):unix()
            local function select_at(cutoff)
                return assert(database.with_db(function(db)
                    return product_repo.trashed(db, h.id, retention.at(cutoff), 5)
                end))
            end
            test.eq(#select_at(at), 0)
            local eligible = select_at(at + 1)
            test.eq(#eligible, 1)
            test.eq(eligible[1].product_id, id)
            test.eq(tonumber(eligible[1].version), trashed.version)
        end)

        test.it("applies each catalog's trash window over the deployment default", function()
            local fast, ordinary, slow = fixture.catalog(), fixture.catalog(), fixture.catalog()
            assert(fast.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 10 } } }))
            assert(slow.call("apply_schema", { declaration = { policy = { trash_days = 30 } } }))
            local ids = {}
            for i, h in ipairs({ fast, ordinary, slow }) do
                assert(h.call("apply", { items = { { product = { sku = "victim" }, create = {} } } }))
                ids[i] = trash_fixture.trash(h, "victim")
            end
            local now = time.now():unix()
            retention.drain(now, { trash_days = 3 })
            test.eq(catalog_fixture.catalog(fast).trashed_count, 1)
            test.is_nil(steps.get(fast, "victim"))
            retention.drain(now + 2 * DAY, { trash_days = 3 })
            test.is_true(assert(fast.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(fast, ids[1])).state, "purged")
            test.eq(assert(trash_fixture.product(ordinary, ids[2])).state, "trashed")
            test.eq(assert(trash_fixture.product(slow, ids[3])).state, "trashed")
            retention.drain(now + 4 * DAY, { trash_days = 3 })
            test.is_true(assert(ordinary.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(ordinary, ids[2])).state, "purged")
            test.eq(trash_fixture.restore(slow, ids[3]).outcome, "updated")
            test.eq(assert(steps.get(slow, "victim")).product.product_id, ids[3])
        end)

        test.it("keeps a purge tombstone through its window and refuses restore", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1, audit_days = 365 } } }))
            assert(h.call("apply", { items = {
                { product = { sku = "victim" }, create = {} },
                { product = { sku = "survivor" }, create = {} },
            } }))
            local early = assert(h.call("list_changes", {})).next
            local id = trash_fixture.trash(h, "victim")
            retention.drain(time.now():unix() + 2 * DAY)
            test.is_true(assert(h.call("settle", {})).done)
            local tomb = assert(trash_fixture.product(h, id))
            test.eq(tomb.state, "purged")
            test.is_nil(next(tomb.document))
            local events = fixture.events(h)
            local purge = assert(events[#events])
            test.eq(purge.type, "kickside.pim.events:product.purged")
            test.eq(purge.subject, "p:" .. id)
            test.eq(purge.body.product_id, id)
            test.eq(purge.body.at, tomb.state_at)
            test.eq(trash_fixture.restore(h, id).outcome, "invalid")
            local purged_at = assert(time.parse(time.RFC3339, tomb.state_at)):unix()
            local function tombstones(before)
                return assert(database.with_db(function(db)
                    return maintenance_repo.tombstones(db, h.id, retention.at(before), 1)
                end))
            end
            test.eq(#tombstones(purged_at), 0)
            test.eq(tombstones(purged_at + 1)[1].product_id, id)
            local bootstrap = assert(h.call("list_changes", { cursor = { seq = 0, product_id = "" }, limit = 1 }))
            test.is_nil(bootstrap.gap)
            retention.drain(purged_at + DAY)
            test.eq(assert(trash_fixture.product(h, id)).state, "purged")
            retention.drain(purged_at + DAY + 1)
            test.is_nil(trash_fixture.product(h, id))
            local gap = assert(h.call("list_changes", { cursor = early }))
            test.eq(assert(gap.gap).floor, tomb.updated_seq)
            test.eq(#gap.items, 0)
            test.is_false(gap.has_more)
            test.eq(gap.next.seq, early.seq)
            local waited = assert(h.call("wait_for_product", { product = { sku = "survivor" },
                predicate = { status = "active" }, cursor = early, timeout_ms = 1000 }))
            test.eq(waited.status, "matched")
            test.is_true(waited.cursor.seq >= tomb.updated_seq)
            local stale = assert(h.call("list_changes", { cursor = bootstrap.next }))
            test.eq(assert(stale.gap).floor, tomb.updated_seq)
            local fresh = assert(h.call("list_changes", { cursor = { seq = 0, product_id = "" }, limit = 1 }))
            test.is_nil(fresh.gap)
            test.eq(fresh.next.expiry_floor, tomb.updated_seq)
            local pull_start = assert(h.call("pull_products", { limit = 1 }))
            test.is_true(pull_start.success)
            test.eq(pull_start.next_cursor.expiry_floor, tomb.updated_seq)
            local pull_next = assert(h.call("pull_products", { cursor = pull_start.next_cursor, limit = 1 }))
            test.is_true(pull_next.success)
            test.eq(pull_next.next_cursor.expiry_floor, tomb.updated_seq)
            local pull = assert(h.call("pull_products", { cursor = early }))
            test.is_false(pull.success)
            test.eq(pull.error.code, "cursor_expired")
            test.eq(pull.error.scope, "flow")
            test.eq(pull.error.details.code, "source_gap")
            test.eq(pull.error.details.floor, tomb.updated_seq)
            test.is_false(pull.error.retriable)
            local retained = assert(h.call("list_history", { product = { id = id } })).entries
            test.eq(#retained, 3)
            test.eq(retained[1].kind, "purged")
            test.eq(retained[1].actor, "system:kickside.pim.retention")
            test.eq(retained[2].kind, "deleted")
            test.eq(retained[3].kind, "created")
        end)

        test.it("does not purge a product restored after the trash scan", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
            assert(h.call("apply", { items = { { product = { sku = "race" }, create = {} } } }))
            local id = trash_fixture.trash(h, "race")
            local before = assert(trash_fixture.product(h, id))
            local resume = hold_purge(h, time.now():unix() + 2 * DAY)
            test.eq(trash_fixture.restore(h, id).outcome, "updated")
            test.is_true(resume().needs_continue)
            local live = assert(h.call("get", { product = { id = id } })).product
            test.eq(live.version, before.version + 1)
            test.eq(assert(trash_fixture.product(h, id)).state, "live")
            for _, event in ipairs(fixture.events(h)) do
                test.is_false(event.type == "kickside.pim.events:product.purged")
            end
        end)

        test.it("defers a product with a newer trash version until the next scan", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
            assert(h.call("apply", { items = { { product = { sku = "changed" }, create = {} } } }))
            local id = trash_fixture.trash(h, "changed")
            local first = assert(trash_fixture.product(h, id))
            local now = time.now():unix() + 2 * DAY
            local resume = hold_purge(h, now)
            test.eq(trash_fixture.restore(h, id).outcome, "updated")
            test.eq(trash_fixture.trash(h, "changed"), id)
            test.is_true(resume().needs_continue)
            local newer = assert(trash_fixture.product(h, id))
            test.eq(newer.state, "trashed")
            test.eq(newer.version, first.version + 2)
            retention.drain(now)
            test.is_true(assert(h.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(h, id)).state, "purged")
        end)

        test.it("reports an isolated catalog failure and continues healthy retention", function()
            local broken, healthy = fixture.catalog(), fixture.catalog()
            local ids = {}
            for i, h in ipairs({ broken, healthy }) do
                assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 } } }))
                assert(h.call("apply", { items = { { product = { sku = "isolation" }, create = {} } } }))
                ids[i] = trash_fixture.trash(h, "isolation")
            end
            faults.arm(broken.id, "purge_refused")
            local now = time.now():unix() + 2 * DAY
            local fault, cursor
            repeat
                local pass = retention.pass(now, nil, cursor)
                cursor = pass.cursor
                for _, blocked in ipairs(pass.blocked) do
                    if blocked.component_id == broken.id then fault = blocked.error end
                end
            until fault or not pass.needs_continue
            test.not_nil(tostring(assert(fault)):find("fixture refused kickside.pim.events:product.purged", 1, true))
            test.eq(assert(trash_fixture.product(broken, ids[1])).state, "trashed")
            retention.drain(now)
            test.is_true(assert(healthy.call("settle", {})).done)
            test.eq(assert(trash_fixture.product(healthy, ids[2])).state, "purged")
        end)

        test.it("persists a full trash page before sweeping the remaining keys", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 10 } } }))
            local create, deletes = {}, {}
            for i = 1, 26 do
                local product = { sku = "trash-page-" .. i }
                create[i] = { product = product, create = {} }
                deletes[i] = { product = product, expect_version = 1, delete = true }
            end
            assert(h.call("apply", { items = create }))
            assert(h.call("apply", { items = deletes }))
            local now = time.now():unix() + 2 * DAY
            local rows = assert(database.with_db(function(db)
                return product_repo.trashed(db, h.id, retention.at(now - DAY), 26)
            end))
            test.eq(#rows, 26)
            local cursor, catalog_cursor
            repeat
                local sweep = retention.pass(now, { maintenance_rows = 500 }, cursor, h.id)
                cursor = sweep.cursor
                local saved = sweep.observation.retention_after
                catalog_cursor = saved and assert(json.decode(saved)) or nil
                if catalog_cursor and catalog_cursor.trash then
                    test.is_true(sweep.needs_continue)
                    break
                end
            until not sweep.needs_continue
            assert(catalog_cursor and catalog_cursor.trash, "the sweep left no trash checkpoint")
            test.eq(assert(json.decode(catalog_cursor.trash)).id, rows[25].product_id)
            retention.drain(now)
            test.is_true(assert(h.call("settle", {})).done)
            test.eq(catalog_fixture.catalog(h).trashed_count, 0)
        end)

        test.it("prunes change history in bounded shares and leaves newer history alone", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { audit_days = 0 } } }))
            assert(h.call("apply", { items = { { product = { sku = "history" }, create = {} } } }))
            test.eq(steps.set(h, "history", "core.gtin", "retention-gtin").outcome, "updated")
            local now = time.now():unix()
            retention.drain(now + 364 * DAY, { audit_days = 106751 })
            local function entries()
                return assert(h.call("list_history", { limit = 100 })).entries
            end
            local before = #entries()
            test.is_true(before >= 2)
            local function prune(cutoff, limit)
                return assert(database.with_tx("prune history", function(tx)
                    return history.prune(tx, h.id, retention.at(cutoff), limit)
                end))
            end
            test.eq(prune(now - DAY, 1), 0)
            test.eq(prune(now + DAY, 1), 1)
            test.eq(#entries(), before - 1)
            test.eq(prune(now + DAY, 100), before - 1)
            test.eq(#entries(), 0)
            test.eq(assert(steps.get(h, "history")).values["core.gtin"].value, "retention-gtin")
        end)
    end)
end

return { run = test.run_cases(define) }
