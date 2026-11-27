-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local identity = require("identity")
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

        test.it("keeps a registered catalog unusable when initial Threads setup fails", function()
            local h = fixture.catalog({ bare = true })
            local key = "interrupted"
            local id = assert(identity.catalog_id(h.actor:id(), key))
            faults.arm(id, "ensure")
            local created, err = h.call("create", { idempotency_key = key })
            test.is_nil(created)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "thread_ensure_failed")

            local function call(op, request)
                return h.executor:call("app:pim_call", { op = op, catalog_id = id, request = request })
            end
            for _, op in ipairs({ "get_catalog", "get_schema", "apply_schema" }) do
                local result, unavailable = call(op, op == "apply_schema" and { declaration = {} } or {})
                test.is_nil(result, op)
                test.eq(assert(unavailable):details().code, "catalog_not_initialized", op)
            end
            local same_key, conflict = h.call("create", { idempotency_key = key })
            test.is_nil(same_key)
            test.eq(assert(conflict):details().code, "catalog_not_initialized")
            local retried = assert(h.call("create", { idempotency_key = "new-key" }))
            test.eq(retried.generation, 1)
            test.is_true(retried.catalog_id ~= id)
            test.is_true(assert(call("delete_component", {})).success)
        end)
    end)
end

return { run = test.run_cases(define) }
