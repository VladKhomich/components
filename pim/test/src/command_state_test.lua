-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local test = require("test")
local database = require("database")
local types = require("types")
local function define()
    test.describe("command state", function()
        test.it("creates a large batch sharing the same indexed term", function()
            local h = fixture.catalog()
            local products = {}
            for n = 1, 260 do
                products[n] = { product = { sku = "batch-" .. n }, create = {},
                    set = { { attr = "core.category", value = "hiking" } } }
            end
            local result = assert(h.call("apply", { items = products }))
            test.eq(#result.outcomes, 260)
            for _, item in ipairs(result.outcomes) do test.eq(item.outcome, "created") end
            test.eq(assert(h.call("query", { count = true })).total, 260)
        end)

        test.it("validates term references against earlier accepted term and product items", function()
            local h = fixture.catalog()
            fixture.seed_terms(h)
            local out, err = h.call("apply", { mode = "independent", items = {
                { product = { sku = "too-early" }, create = {}, set = { { attr = "core.category", value = "new" } } },
                { term = { vocabulary = "categories", code = "new" }, labels = { en = "New" } },
                { product = { sku = "first" }, create = {}, set = { { attr = "core.category", value = "new" } } },
                { term = { vocabulary = "categories", code = "new" }, retired = true },
                { product = { sku = "second" }, create = {}, set = { { attr = "core.category", value = "new" } } },
                { term = { vocabulary = "categories", code = "hiking" }, retired = true },
                { product = { sku = "retired" }, create = {}, set = { { attr = "core.category", value = "hiking" } } },
            } })
            test.is_nil(err, tostring(err))
            for i, expected in ipairs({ "invalid", "created", "created", "invalid", "created", "updated", "invalid" }) do
                test.eq(out.outcomes[i].outcome, expected)
            end
            test.eq(out.outcomes[1].findings[1].code, "invalid_reference")
            test.eq(h.call("get", { product = { sku = "second" } }).values["core.category"].value.ref[2], "categories:new")
        end)

        test.it("refuses deleting a parent after accepting its child", function()
            local h = fixture.catalog()
            local out, err = h.call("apply", { items = {
                { product = { sku = "parent" }, create = { family = "footwear" } },
                { product = { sku = "child" }, create = { parent = { sku = "parent" } }, set = { { attr = "core.color", value = "moss" } } },
                { product = { sku = "parent" }, expect_version = 1, delete = true },
            } })
            test.is_nil(err)
            test.eq(out.outcomes[3].outcome, "invalid")
        end)
        test.it("refuses deleting a target after accepting a reference", function()
            local h = fixture.catalog()
            local created = assert(h.call("apply", { items = { { product = { sku = "target" }, create = {} } } }))
            local id = created.outcomes[1].product_id
            local out, err = h.call("apply", { items = {
                { product = { sku = "holder" }, create = {}, set = { { attr = "core.related", value = { { ref = { "product", id } } } } } },
                { product = { id = id }, expect_version = 1, delete = true },
            } })
            test.is_nil(err)
            test.eq(out.outcomes[2].outcome, "invalid")
        end)
    end)

end
return { run = test.run_cases(define) }
