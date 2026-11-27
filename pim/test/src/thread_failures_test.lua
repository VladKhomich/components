-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local faults = require("faults")
local test = require("test")

local function define()
    test.describe("Threads failures through catalog commands", function()
        test.it("returns the append refusal and leaves the idempotent command retryable", function()
            local h = fixture.catalog()
            faults.arm(h.id, "append")
            local request = { idempotency = { namespace = "test", key = "append-fault" }, items = { { product = { sku = "RETRY" }, create = {} } } }
            local result, err = h.call("apply", request)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "append_failed")

            local product, read_err = h.call("get", { product = { sku = "RETRY" } })
            test.is_nil(product)
            test.eq(assert(read_err):kind(), errors.NOT_FOUND)
            local committed = assert(h.call("apply", request))
            test.eq(committed.outcomes[1].outcome, "created")
            test.eq(assert(h.call("apply", request)).seq, committed.seq)
        end)
    end)
end

return { run = test.run_cases(define) }
