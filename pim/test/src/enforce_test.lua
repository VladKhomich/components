-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Enforced checks (spec 3.4): a family check with enforce: write runs in
-- prepare as the caller on the products of the level that owns what it reads;
-- its findings reject the item before any state changes. Restore and import
-- are exempt; proposals meet the same checks when proposed and when decided.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local types = require("types")
local json = require("json")

type Map = { [string]: unknown }

local copy = steps.copy

-- footwear returns the fixture family with the given checks.
local function footwear(checks: { Map }): Map
    local family = copy(fixture.DECLARATION.families[1]) :: Map
    family.checks = checks
    return family
end

local WEIGHT = { check = "app:weight_check", reads = { "logistics.net_weight" }, config = { max = 2 }, enforce = "write" }

local function enforced(h: fixture.Handle, checks: { Map })
    local _, err = h.call("apply_schema", { declaration = { plugins = { { use = "app:seam_fixture" } }, families = { footwear(checks) } } })
    assert(not err, tostring(err))
    steps.rebuilt(h)
    steps.checked(h)
end

local function define()
    test.describe("enforced checks", function()
        test.it("checks native status on creation, updates and promotion while readiness has no transition", function()
            local h = fixture.catalog()
            local function status_check(previous: string?, proposed: string?, write: boolean): Map
                return { check = "app:status_check", reads = { "core.name" }, enforce = write and "write" or nil,
                    config = { previous = previous, proposed = proposed } }
            end
            enforced(h, { status_check(nil, "draft", true) })
            local created = steps.one(h, { product = { sku = "REVIEW" }, create = { family = "footwear" }, status = "draft" })
            test.eq(created.outcome, "created", json.encode(created))

            enforced(h, { status_check("draft", "draft", true) })
            local edited = steps.set(h, "REVIEW", "core.name", "Draft name", { locale = "en" })
            test.eq(edited.outcome, "updated", json.encode(edited))

            enforced(h, { status_check("draft", "active", true) })
            local promoted = steps.one(h, { product = { sku = "REVIEW" }, expect_version = "any", status = "active" })
            test.eq(promoted.outcome, "invalid", json.encode(promoted))
            test.eq(assert(promoted.findings)[1].code, "promotion_requires_approval")
            test.eq(assert(steps.get(h, "REVIEW")).product.status, "draft")

            enforced(h, { status_check(nil, nil, false) })
            fixture.boot(h)
            steps.rebuilt(h)
            steps.checked(h)
            local leaf = assert(steps.get(h, "RDG-moss-40"))
            test.eq(#leaf.readiness.web, 0)
            local release = assert(h.call("release", { items = { { product = { sku = "RDG-moss-40" },
                expect_version = leaf.product.version, channels = { "web" } } } })) :: types.ApplyResult
            test.eq(release.outcomes[1].outcome, "released", json.encode(release))
        end)

        test.it("compiles enforce: write only for an interactive check whose reads share one owning level", function()
            local h = fixture.catalog()
            for _, bad in ipairs({
                { check = "app:weight_check", reads = { "logistics.net_weight" }, cost = "release", enforce = "write" },
                { check = "app:weight_check", reads = { "logistics.net_weight", "core.name" }, enforce = "write" },
                { check = "app:weight_check", enforce = "write" },
                { check = "app:weight_check", reads = { "logistics.net_weight" }, enforce = "always" },
            } :: { Map }) do
                local _, err = h.call("plan_schema", { declaration = { plugins = { { use = "app:seam_fixture" } }, families = { footwear({ bad }) } } })
                test.not_nil(err, json.encode(bad))
                test.eq((err :: error):kind(), errors.INVALID)
            end
            enforced(h, { WEIGHT })
            enforced(h, { { check = "app:weight_check", reads = { "core.name", "core.category" }, enforce = "write", config = { max = 2 } } })
        end)

        test.it("rejects a write its findings fail and leaves the product as it was", function()
            local h = fixture.catalog()
            fixture.boot(h)
            enforced(h, { WEIGHT })
            local before = steps.version(h, "RDG-moss-40")
            local heavy = steps.set(h, "RDG-moss-40", "logistics.net_weight", "3.5")
            test.eq(heavy.outcome, "invalid", json.encode(heavy))
            local finding = assert(heavy.findings)[1]
            test.eq(finding.code, "too_heavy")
            test.eq(finding.check, "app:weight_check")
            test.eq(steps.version(h, "RDG-moss-40"), before)
            test.eq(steps.set(h, "RDG-moss-40", "logistics.net_weight", "1.5").outcome, "updated")
            local created = h.call("apply", { items = { { product = { sku = "RDG-moss-44" }, create = { parent = { sku = "RDG-moss" } },
                set = { { attr = "core.size", value = 44 }, { attr = "logistics.net_weight", value = "9" } } } } }) :: types.ApplyResult
            test.eq(created.outcomes[1].outcome, "invalid", json.encode(created))
            test.is_nil((steps.get(h, "RDG-moss-44")))
        end)

        test.it("runs only on the level that owns the reads and rejects when the check cannot run", function()
            local h = fixture.catalog()
            fixture.boot(h)
            enforced(h, { { check = "app:raising_check", reads = { "logistics.net_weight" }, enforce = "write" } })
            test.eq(steps.set(h, "RDG", "core.name", "Ridgeline II", { locale = "en" }).outcome, "updated")
            local out = steps.set(h, "RDG-moss-40", "core.gtin", "0400moss40x")
            test.eq(out.outcome, "invalid", json.encode(out))
            test.eq(assert(out.findings)[1].code, "check_unavailable")
        end)

        test.it("exempts restore and import", function()
            local h = fixture.catalog()
            fixture.boot(h)
            test.eq(steps.set(h, "RDG-moss-40", "logistics.net_weight", "3.5").outcome, "updated")
            enforced(h, { WEIGHT })
            local id = assert(steps.get(h, "RDG-moss-40")).product.product_id
            local trashed = h.call("apply", { items = { { product = { sku = "RDG-moss-40" }, expect_version = steps.version(h, "RDG-moss-40"), delete = true } } }) :: types.ApplyResult
            test.is_true(trashed.outcomes[1].trashed == true, json.encode(trashed))
            local restored = h.call("apply", { items = { { product = { id = id }, expect_version = "any", restore = true } } }) :: types.ApplyResult
            test.is_true(restored.outcomes[1].restored == true, json.encode(restored))
            local again = steps.set(h, "RDG-moss-40", "core.gtin", "0400moss40y")
            test.eq(again.outcome, "invalid", json.encode(again))
        end)

        test.it("refuses a failed check at proposal admission and requires renewed review when checks change", function()
            local h = fixture.catalog()
            fixture.boot(h)
            enforced(h, { WEIGHT })
            local _, perr = h.call("propose", { items = { { product = { sku = "RDG-moss-40" }, set = { { attr = "logistics.net_weight", value = "3.5" } } } } })
            test.not_nil(perr)
            test.eq((perr :: error):kind(), errors.INVALID)
            local proposed, ok = h.call("propose", { items = { { product = { sku = "RDG-moss-40" }, set = { { attr = "logistics.net_weight", value = "1.9" } } } } })
            test.is_nil(ok)
            enforced(h, { { check = "app:weight_check", reads = { "logistics.net_weight" }, config = { max = 1 }, enforce = "write" } })
            local proposal_id = (proposed :: Map).proposal_id
            local decided, err = h.call("decide", { proposal_id = proposal_id, decision = "accept" })
            test.is_nil(decided)
            test.eq(assert(err):details().code, "schema_generation_conflict")
            local rejected = assert(h.call("decide", { proposal_id = proposal_id, decision = "reject" }))
            test.eq(rejected.status, "rejected")
        end)
    end)
end

return { run = test.run_cases(define) }
