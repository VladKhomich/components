-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local policy = require("policy")
local function define()
    test.describe("retention eligibility deadlines", function()
        test.it("starts Core retention while PIM retention uses the explicit sweep", function()
            local service = assert(registry.get("kickside.core.retention.service:sweeper.service"))
            test.is_true(service.data.lifecycle.auto_start)
            local owners = assert(registry.find({ ["meta.type"] = "kickside.retention.owner" }))
            for _, owner in ipairs(owners) do
                test.is_false(owner.id == "kickside.pim.jobs:owner", "wall-clock PIM retention shares the explicit sweep checkpoint")
            end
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
            test.eq(saved.product_after, "round")
        end)
    end)
end
return { run = test.run_cases(define) }
