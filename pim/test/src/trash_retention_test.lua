-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Trash, restore, purge and retention: a trashed product frees its keys, restore
-- revalidates at the head, and the retention owner purges past the window,
-- leaves tombstones, prunes them and the change history, and raises the floor.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local trash_fixture = require("trash_fixture")

local function define()
    test.describe("retention of fresh trash and history", function()
        test.it("preserves restorable trash through a sweep", function()
            local h = fixture.catalog()
            fixture.boot(h)
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } }))
            local id = trash_fixture.trash(h, "RDG-moss-40")
            test.is_true(assert(fixture.retain()).success)
            test.eq(tonumber(assert(h.call("component_meta", {})).trashed_count), 1)
            test.is_nil(steps.get(h, "RDG-moss-40"))
            test.eq(trash_fixture.restore(h, id).outcome, "updated")
            test.eq(assert(steps.get(h, "RDG-moss-40")).product.product_id, id)
        end)

        test.it("retains recent history when audit zero selects the default window", function()
            local h = fixture.catalog()
            fixture.boot(h)
            assert(h.call("apply_schema", { declaration = { policy = { audit_days = 0 } } }))
            local product = assert(steps.get(h, "RDG-moss-40")).product
            test.eq(steps.set(h, "RDG-moss-40", "core.gtin", "retention-gtin").outcome, "updated")
            test.is_true(assert(fixture.retain()).success)
            local changes = assert(h.call("list_history", { product = { id = product.product_id } }))
            test.is_true(#changes.entries > 0)
            local current = assert(steps.get(h, "RDG-moss-40"))
            test.eq(current.values["core.gtin"].value, "retention-gtin")
        end)
    end)
end

return { run = test.run_cases(define) }
