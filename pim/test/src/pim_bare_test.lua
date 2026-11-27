-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local fixture = require("fixture")
local registry = require("registry")
local test = require("test")

local function cases()
    test.describe("Bare PIM host", function()
        test.it("boots the catalog host without a plugin binding or package", function()
            test.eq(#assert(contract.find_implementations("kickside.pim:plugin")), 0)
            for _, namespace in ipairs({ "example.shelf", "example.third", "example.cap.consumer", "example.cap.provider", "app.compliance" }) do
                test.is_nil(registry.get(namespace .. ":definition"))
            end
            local h = fixture.catalog()
            test.eq(#assert(h.call("schema_options", {})).plugins, 0)
            test.eq(#assert(h.call("get_schema", {})).plugins, 0)
            test.is_true(fixture.boot(h).applied)
            test.eq(assert(h.call("get", { product = { sku = "RDG" } })).product.sku, "RDG")
        end)
    end)
end

return { run = test.run_cases(cases) }
