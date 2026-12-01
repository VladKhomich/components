-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local test = require("test")

local function define()
    test.describe("portable export snapshot", function()
        test.it("exports the declaration and products of one catalog snapshot", function()
            local h = fixture.catalog({ bare = true })
            assert(h.call("apply", { items = { { product = { sku = "SNAPSHOT" }, create = {} } } }))
            local exported = assert(h.call("portable", { method = "export",
                args = { storage_id = "app:exports", path = "snapshot-" .. h.id } }))
            test.is_true(exported.success, tostring(exported.error))
            test.eq(exported.manifest.counts.products, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
