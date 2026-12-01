-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local faults = require("faults")
local fixture = require("fixture")
local test = require("test")

local function define()
    test.describe("catalog settings failures", function()
        for _, case in ipairs({
            { mode = "unreadable", kind = errors.UNAVAILABLE, code = "settings_unavailable", retryable = true },
            { mode = "bad_value", kind = errors.INTERNAL, code = "settings_value_invalid", retryable = false },
            { mode = "native", kind = errors.PERMISSION_DENIED, code = "settings_access_denied", retryable = false },
        }) do
            test.it("reports " .. case.code .. " before applying the command", function()
                local h = fixture.catalog({ bare = true })
                faults.arm(h.actor:id(), case.mode)
                local result, err = h.call("apply", { items = { { product = { sku = "SETTINGS" }, create = {} } } })
                test.is_nil(result)
                test.eq(assert(err):kind(), case.kind)
                test.eq(err:details().code, case.code)
                test.eq(err:retryable(), case.retryable)
                if case.mode == "native" then test.eq(err:details().marker, "kept") end
                if case.mode == "bad_value" then test.eq(err:details().key, "audit_days") end
                local product, missing = h.call("get", { product = { sku = "SETTINGS" } })
                test.is_nil(product)
                test.eq(assert(missing):kind(), errors.NOT_FOUND)
            end)
        end
    end)
end

return { run = test.run_cases(define) }
