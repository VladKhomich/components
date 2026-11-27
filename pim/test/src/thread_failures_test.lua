-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local sql = require("sql")
local test = require("test")

local function define()
    test.describe("Threads failures through catalog commands", function()
        test.it("returns the append refusal and leaves the idempotent command retryable", function()
            local h = fixture.catalog()
            local db = assert(sql.get("app:db"))
            assert(db:execute("CREATE TABLE IF NOT EXISTS pim_test_thread_fault (thread_id TEXT PRIMARY KEY, fault TEXT NOT NULL)", {}))
            assert(db:execute("INSERT INTO pim_test_thread_fault VALUES ($1, 'append')", { h.id }))
            assert(db:release())
            local request = { idempotency_key = "append-fault", items = { { product = { sku = "RETRY" }, create = {} } } }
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
