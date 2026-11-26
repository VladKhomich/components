-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local catalog_fixture = require("catalog_fixture")
local catalog_fold = require("catalog_fold")
local database = require("database")
local types = require("types")
local time = require("time")
local json = require("json")

local CHECK = "app:weight_check"
local LEAF = "RDG-moss-40"
local CHANGED = "kickside.pim.events:product.changed"
local CHECKED = "kickside.pim.events:product.checked"
type Stamp = { generation: integer, findings: { [string]: { types.Finding } } }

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

local function checked(h: fixture.Handle, id: string, after: integer): unknown
    local until_at = time.now():unix_nano() + 20 * time.SECOND
    repeat
        local page = assert(h.call("events", { after = after }))
        for _, event in ipairs(page.events) do
            if event.type == CHECKED and (type(event.body) == "string" and json.decode(event.body) or event.body).product_id == id then return event.body end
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
            local stamp = assert((last.body :: types.JsonObject).checks, "product.changed carries its interactive findings") :: Stamp
            test.eq(stamp.generation, catalog_fixture.catalog(h).generation)
            test.eq(stamp.findings[CHECK][1].code, "too_heavy")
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
            test.eq(#readiness(h), 0)
        end)
    end)
end

return { run = test.run_cases(define) }
