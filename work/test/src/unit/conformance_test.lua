-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local security = require("security")

local function define()
    test.describe("module declarations", function()
        test.it("grants deferred identity resolution to each exact worker", function()
            local actor = security.new_actor("worker-probe", {})
            for _, name in ipairs({ "migrate", "rebalance", "recompute", "reindex", "process", "advance" }) do
                local id = "kickside.work.jobs:" .. name
                local worker = assert(registry.get(id))
                local allowed = false
                for _, policy_id in ipairs(worker.data.security and worker.data.security.policies or {}) do
                    local policy = assert(security.policy(policy_id))
                    if policy:evaluate(actor, "kickside.execution.defer", id) == "allow" then allowed = true end
                    test.eq(policy:evaluate(actor, "kickside.execution.defer", id .. "_batch"), "undefined", id)
                end
                test.is_true(allowed, id)
            end
        end)
    end)
end

return { run = test.run_cases(define) }
