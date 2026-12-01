-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local scoped = require("scoped")
local test = require("test")

local function define()
    test.describe("HTTP request admission", function()
        test.it("refuses an oversized raw body before applying its product", function()
            local owner = scoped.member()
            local h = scoped.catalog(owner, true)
            local body = string.rep(" ", 4194305) ..
                '{"items":[{"product":{"sku":"OVERSIZED"},"create":{}}]}'
            local response = owner.raw("POST", "/" .. h.id .. "/apply", body)
            test.eq(response.status, 400)
            local product, err = h.call("get", { product = { sku = "OVERSIZED" } })
            test.is_nil(product)
            test.eq(assert(err):kind(), errors.NOT_FOUND)
        end)
    end)
end

return { run = test.run_cases(define) }
