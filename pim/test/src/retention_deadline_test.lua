-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local policy = require("policy")
local function define()
    test.describe("retention eligibility deadlines", function()
        test.it("starts Core retention from the host service declaration", function()
            local service = assert(registry.get("kickside.core.retention.service:sweeper.service"))
            test.is_true(service.data.lifecycle.auto_start)
        end)
        test.it("advances one catalog at a time and resets the checkpoint after the last catalog", function()
            local position = { catalog_id = "", inclusive = 0, product_after = "" }
            for _, id in ipairs({ "Catalog-A", "catalog-a", "catalog-z" }) do
                local more = id ~= "catalog-z"
                position = policy.sweep_position(position, id, more, false, "round", 1000, 500, 0)
                test.eq(position.catalog_id, more and id or "")
                test.eq(position.inclusive, 0)
                test.eq(position.product_after, more and "round" or "")
            end
        end)
        test.it("keeps future eligibility and resumes immediately at its deadline", function()
            local position = { catalog_id = "catalog-a", inclusive = 0, product_after = "" }
            local saved, pending, deadline = policy.sweep_position(position, nil, false, false, "round", 1000, 999, 0)
            test.is_false(pending)
            test.eq(deadline, 1000)
            test.eq(saved.product_after, "")
            saved, pending, deadline = policy.sweep_position(position, nil, false, false, "round", 1000, 1000, 0)
            test.is_true(pending)
            test.is_nil(deadline)
            test.eq(saved.product_after, "round")
        end)
    end)
end
return { run = test.run_cases(define) }
