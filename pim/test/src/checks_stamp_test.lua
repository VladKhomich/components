-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local catalog_fixture = require("catalog_fixture")
local catalog_fold = require("catalog_fold")
local database = require("database")
local types = require("types")
local time = require("time")
local command_checks = require("command_checks")
local clock = require("clock")
local writer = require("writer")

local CHECK = "app:weight_check"
local LEAF = "RDG-moss-40"
local CHANGED = "kickside.pim.events:product.changed"
local CHECKED = "kickside.pim.events:product.checked"
type Attempt = { catalog_id: string, head: integer, result: types.CheckedBody }

local function setup(): fixture.Handle
    local h = fixture.catalog()
    local family = steps.copy(fixture.DECLARATION.families[1]) :: types.FamilyDecl
    family.checks = { { check = CHECK, reads = { "logistics.net_weight" }, config = { max = 2 } } }
    assert(h.call("apply_schema", { declaration = { families = { family } } }))
    steps.rebuilt(h)
    fixture.boot(h)
    return h
end

local function readiness(h: fixture.Handle): { types.Finding }
    return assert(assert(steps.get(h, LEAF)).readiness).web
end

local function checked(h: fixture.Handle, id: string, after: integer): types.CheckedBody?
    local until_at = time.now():unix_nano() + 20 * time.SECOND
    repeat
        for _, event in ipairs(fixture.events(h)) do
            local body = event.body :: types.JsonObject
            if event.type == CHECKED and (tonumber(event.seq) or 0) > after and body.product_id == id then return body :: types.CheckedBody end
        end
        time.after("50ms"):receive()
    until time.now():unix_nano() >= until_at
    return nil
end

local function define()
    test.describe("interactive check stamps", function()
        test.it("returns a written item with its findings already in readiness and in the event", function()
            local h = setup()
            local changed = steps.set(h, LEAF, "logistics.net_weight", "3")
            test.eq(changed.outcome, "updated")
            test.eq(readiness(h)[1].code, "too_heavy")
            local events = fixture.events(h)
            local last = events[#events]
            test.eq(last.type, CHANGED)
            local stamp = assert((last.body :: types.JsonObject).checks, "product.changed carries its interactive findings") :: types.CheckStamp
            test.eq(stamp.generation, catalog_fixture.catalog(h).generation)
            test.eq(stamp.findings[CHECK][1].code, "too_heavy")
        end)

        test.it("skips a stale checked append after a newer write and stamps the current item when due", function()
            local h = setup()
            local sampled = assert(steps.get(h, LEAF)).product
            local current = catalog_fixture.catalog(h)
            local result: types.CheckedBody = { product_id = sampled.product_id, version = sampled.version,
                generation = current.generation, findings = { [CHECK] = { { code = "stale" } } } }
            local updated = steps.set(h, LEAF, "logistics.net_weight", "3")
            local head = catalog_fixture.catalog(h).applied_seq
            test.eq(updated.version, sampled.version + 1)
            local outcome = assert(h.executor:call("app:attempt_checks_stamp", { catalog_id = h.id, head = head, result = result }))
            test.is_false(outcome.appended)
            test.eq(catalog_fixture.catalog(h).applied_seq, head)
            test.eq(readiness(h)[1].code, "too_heavy")

            test.eq(steps.set(h, "RDG", "core.care", "Changed after the snapshot").outcome, "updated")
            local stamped = assert(checked(h, sampled.product_id, head))
            test.eq(stamped.version, updated.version)
            test.eq(stamped.findings[CHECK][1].code, "too_heavy")
            steps.checked(h)
            test.eq(readiness(h)[1].code, "too_heavy")

            local settled = catalog_fixture.catalog(h)
            local db = assert(database.open())
            local tx = assert(db:begin())
            local seq = settled.applied_seq + 1
            local old_generation = { product_id = result.product_id, version = stamped.version,
                generation = result.generation - 1, findings = result.findings }
            local folded, err = catalog_fold.fold(tx, db:type(), h.id, {
                { type = CHECKED, seq = seq, body = result },
                { type = CHECKED, seq = seq + 1, body = old_generation },
            }, seq + 1, 100, 90)
            local rows = assert(tx:query("SELECT findings FROM " .. settled.item_table .. "_item WHERE product_id = $1",
                { sampled.product_id }))
            assert(tx:rollback())
            assert(db:release())
            assert(folded, tostring(err))
            test.not_nil(string.find(rows[1].findings :: string, "too_heavy", 1, true))
            test.is_nil(string.find(rows[1].findings :: string, '"stale"', 1, true))
        end)

        test.it("checks a due item when the thread head contains an unrelated event", function()
            local h = setup()
            local leaf = assert(steps.get(h, LEAF)).product
            local projected = catalog_fixture.catalog(h).applied_seq
            local db = assert(database.open())
            assert(db:execute([[UPDATE kickside_pim_product SET check_due_seq = $1
                WHERE catalog_id = $2 AND product_id = $3]], { projected, h.id, leaf.product_id }))
            assert(db:release())
            local unrelated = assert(h.call("inventory_stock_changed", { product_id = leaf.product_id }))
            local settled = assert(h.call("settle", {}))
            test.eq(settled.last_seq, unrelated.max_seq)
            test.eq(catalog_fixture.catalog(h).applied_seq, projected)
            local batch, err = h.executor:call("kickside.pim.jobs:checks_batch",
                { catalog_id = h.id, deadline = clock.deadline(5000).at })
            assert(batch, tostring(err))
            test.is_false(batch.continue)
            test.eq(assert(checked(h, leaf.product_id, math.tointeger(unrelated.max_seq))).version, leaf.version)
        end)

        test.it("rescans live items in check-backed families after a plugin rebuild", function()
            local h = setup()
            local plugin = "app:strict_plugin"
            assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } },
                plugin_configs = { [plugin] = { endpoint = "before" } } }))
            steps.rebuilt(h)
            steps.checked(h)
            local before = catalog_fixture.catalog(h)
            local leaf = assert(steps.get(h, LEAF)).product
            assert(h.executor:call("app:plugin_rebuild", { catalog_id = h.id, plugin = plugin }))
            local stamped = assert(checked(h, leaf.product_id, before.applied_seq))
            test.eq(stamped.version, leaf.version)
            test.eq(stamped.generation, before.generation)
            steps.checked(h)
            local count = 0
            for _, event in ipairs(fixture.events(h)) do
                if event.type == CHECKED and (tonumber(event.seq) or 0) > before.applied_seq then count = count + 1 end
            end
            test.eq(count, 6)
            test.is_nil(catalog_fixture.catalog(h).checks_rescan_after)
        end)

        test.it("marks descendants pending in the fold and settles them through the check job", function()
            local h = setup()
            local current = catalog_fixture.catalog(h)
            local root = assert(steps.get(h, "RDG")).product.product_id
            local leaf = assert(steps.get(h, LEAF)).product.product_id
            local seq = current.applied_seq + 1
            local db = assert(database.open())
            local tx = assert(db:begin())
            local folded, err = catalog_fold.fold(tx, db:type(), h.id, {
                { type = CHANGED, seq = seq, body = { product_id = root, generation = current.generation,
                    patch = { { a = current.compiled.attributes["core.care"].id, c = "", v = "From the model" } },
                    actor = h.actor:id(), at = "2026-01-01T00:00:00Z" } },
            }, seq, 100, 90)
            local rows = assert(tx:query("SELECT findings FROM " .. current.item_table .. "_item WHERE product_id = $1", { leaf }))
            assert(tx:rollback())
            assert(db:release())
            assert(folded, tostring(err))
            test.is_true(string.find(rows[1].findings :: string, "check_pending", 1, true) ~= nil)
            test.eq(#folded.jobs, 1)

            test.eq(steps.set(h, "RDG", "core.care", "From the model").outcome, "updated")
            test.not_nil(checked(h, leaf, current.applied_seq))
            steps.checked(h)
            test.eq(#readiness(h), 0)
        end)
    end)
end

local function attempt(input: Attempt): ({ appended: boolean }?, error?)
    local seq, err = command_checks.stamp(writer.system, input.catalog_id, input.result, input.head, clock.deadline(5000))
    if err then return nil, err end
    return { appended = seq ~= nil }, nil
end

return { run = test.run_cases(define), attempt = attempt }
