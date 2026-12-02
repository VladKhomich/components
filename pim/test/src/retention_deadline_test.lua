-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local policy = require("policy")
local function define()
    test.describe("retention eligibility deadlines", function()
        test.it("starts Core retention while PIM uses the explicit sweep clock", function()
            local service = assert(registry.get("kickside.core.retention.service:sweeper.service"))
            test.is_true(service.data.lifecycle.auto_start)
            local owner = assert(registry.get("kickside.pim.jobs:owner"))
            test.is_false(owner.meta.type == "kickside.retention.owner", "wall-clock PIM retention shares the explicit sweep checkpoint")
        end)
        test.it("advances one catalog at a time and resets the checkpoint after the last catalog", function()
            local position = { catalog_id = "", inclusive = 0, product_after = "" }
            for _, id in ipairs({ "Catalog-A", "catalog-a", "catalog-z" }) do
                local more = id ~= "catalog-z"
                position = policy.sweep_position(position, {
                    last_catalog_id = id, scan_more = more, backlog = false, deferred = false,
                    cycle = "round", deadline_ms = 1000, now_ms = 500, cleanup_turn = 0,
                })
                test.eq(position.catalog_id, more and id or "")
                test.eq(position.inclusive, 0)
                test.eq(position.product_after, more and "round" or "")
            end
        end)
        test.it("keeps future eligibility and resumes immediately at its deadline", function()
            local position = { catalog_id = "catalog-a", inclusive = 0, product_after = "" }
            local progress = { scan_more = false, backlog = false, deferred = false,
                cycle = "round", deadline_ms = 1000, now_ms = 999, cleanup_turn = 0 }
            local saved, pending, deadline = policy.sweep_position(position, progress)
            test.is_false(pending)
            test.eq(deadline, 1000)
            test.eq(saved.product_after, "")
            progress.now_ms = 1000
            saved, pending, deadline = policy.sweep_position(position, progress)
            test.is_true(pending)
            test.is_nil(deadline)
            test.eq(saved.product_after, "", "the next pass checks archive classes against the new cutoff")
        end)
        test.it("starts another pass when trash becomes eligible in an already scanned catalog", function()
            local due_at = 1000
            local position = policy.sweep_position(
                { catalog_id = "", inclusive = 0, product_after = "" },
                { last_catalog_id = "catalog-a", scan_more = true, backlog = false, deferred = false,
                    cycle = "round", deadline_ms = due_at, now_ms = due_at - 1, cleanup_turn = 0 })
            test.eq(position.deadline_ms, due_at)
            position = policy.sweep_position(position, {
                last_catalog_id = "catalog-b", scan_more = true, backlog = position.pending == 1, deferred = false,
                cycle = "round", deadline_ms = position.deadline_ms, now_ms = due_at, cleanup_turn = 0,
            })
            local wrapped, pending = policy.sweep_position(position, {
                last_catalog_id = "catalog-c", scan_more = false, backlog = position.pending == 1, deferred = false,
                cycle = "round", deadline_ms = position.deadline_ms, now_ms = due_at + 1, cleanup_turn = 0,
            })
            test.eq(wrapped.catalog_id, "")
            test.is_true(pending, "the wrapped sweep owes catalog-a another visit")
        end)
        test.it("keeps a deadline that expires while the page cannot advance the catalog cursor", function()
            local position = { catalog_id = "catalog-a", inclusive = 0, product_after = "round", deadline_ms = 1000 }
            local saved, pending, deadline = policy.sweep_position(position, {
                scan_more = true, backlog = false, deferred = false, cycle = "round",
                deadline_ms = position.deadline_ms, now_ms = 1000, cleanup_turn = 0,
            })
            test.eq(saved.catalog_id, "catalog-a")
            test.eq(saved.deadline_ms, 1000)
            test.is_true(pending)
            test.is_nil(deadline)
        end)
    end)
end
return { run = test.run_cases(define) }
