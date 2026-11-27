-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local catalog_fixture = require("catalog_fixture")
local types = require("types")
local time = require("time")

local CHECK = "app:weight_check"
local LEAF = "RDG-moss-40"
local CHANGED = "kickside.pim.events:product.changed"
local CHECKED = "kickside.pim.events:product.checked"

local function setup(): fixture.Handle
    local h = fixture.catalog()
    local family = steps.copy(fixture.DECLARATION.families[1]) :: types.FamilyDecl
    family.checks = { { check = CHECK, reads = { "logistics.net_weight" }, config = { max = 2 } } }
    assert(h.call("apply_schema", { declaration = { plugins = { { use = "app:seam_fixture" } }, families = { family } } }))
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


        test.it("checks descendants after a committed parent change", function()
            local h = setup()
            local current = catalog_fixture.catalog(h)
            local leaf = assert(steps.get(h, LEAF)).product.product_id
            test.eq(steps.set(h, "RDG", "core.care", "From the model").outcome, "updated")
            test.not_nil(checked(h, leaf, current.applied_seq))
            steps.checked(h)
            test.eq(#readiness(h), 0)
        end)
    end)
end

return { run = test.run_cases(define) }
