-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local fixture = require("fixture")
local registry = require("registry")
local test = require("test")

local function cases()
    test.describe("Bare PIM host", function()
        test.it("boots the catalog host without a plugin binding or package", function()
            for _, seam in ipairs({ "plugin", "schema_provider", "attribute_type", "family_check", "scope", "link_target" }) do
                local id = "kickside.pim:" .. seam
                local bindings = assert(contract.find_implementations(id))
                table.sort(bindings)
                local expected = seam == "link_target"
                    and "kickside.pim.binding:asset_target,kickside.pim.binding:component_target" or ""
                test.eq(table.concat(bindings, ","), expected, id)
            end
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
