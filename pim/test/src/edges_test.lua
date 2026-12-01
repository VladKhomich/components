-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Edge cases in narrowing, shapes and declaration merging.
local test = require("test")
local json = require("json")
local declaration = require("declaration")
local changes_of = require("changes")
local narrow = require("narrow")
local shape = require("shape")
local types = require("types")

type Map = { [string]: unknown }
type Named = { name: string }

local function key(e: Named): string? return e.name end

local function attribute(unique: boolean): types.Attribute
    return { id = 1, code = "a", aspect = "x", type = "t", form = "text", scope = {}, cardinality = "one", index = "none", unique = unique,
        config = {}, status = "active", index_contexts = {} }
end

local function define()
    test.describe("narrow", function()
        test.it("reads integers from numbers and numeric text", function()
            test.eq(narrow.int(5), 5)
            test.eq(narrow.int("5"), 5)
            test.eq(narrow.int(5.0), 5)
        end)
        test.it("refuses what is not an integer", function()
            test.is_nil(narrow.int(5.5))
            test.is_nil(narrow.int("x"))
            test.is_nil(narrow.int(nil))
            test.is_nil(narrow.int({}))
            test.is_nil(narrow.int(true))
        end)
        test.it("reads only strings as text", function()
            test.eq(narrow.text("a"), "a")
            test.eq(narrow.text(""), "")
            test.is_nil(narrow.text(5))
            test.is_nil(narrow.text(nil))
        end)
    end)

    test.describe("shape edges", function()
        local function ok(schema: types.JsonObject, value: unknown) test.is_nil(shape.check(shape.tolerant(schema), value, "probe")) end
        local function bad(schema: types.JsonObject, value: unknown) test.not_nil(shape.check(shape.tolerant(schema), value, "probe")) end

        test.it("applies list rules inside nested lists and objects", function()
            local schema: types.JsonObject = { type = "array", items = { type = "object", required = { "n" }, properties = { n = { type = "array", items = { type = "integer" } } } } }
            ok(schema, { { n = { 1 } }, { n = {} } })
            bad(schema, { { n = { "x" } } })
            bad(schema, { {} })
        end)
        test.it("keeps minItems and required over an empty table", function()
            bad({ type = "array", minItems = 1 }, {})
            ok({ type = "array", minItems = 0 }, {})
            bad({ type = "object", required = { "a" } }, {})
            bad({ type = "object", minProperties = 1 }, {})
            bad({ type = "object", required = { "a" } }, json.decode("[]"))
            bad({ type = "array", minItems = 1 }, json.decode("{}"))
            ok({ type = "object", required = {} }, {})
        end)

        test.it("honours additionalProperties given as a schema", function()
            local schema: types.JsonObject = { type = "object", additionalProperties = { type = "array", items = { type = "string" } } }
            ok(schema, { a = {}, b = { "x" } })
            bad(schema, { a = { 1 } })
        end)
        test.it("keeps anyOf, enum and minimum working", function()
            ok({ anyOf = { { type = "string" }, { type = "array", items = { type = "integer" } } } }, {})
            ok({ enum = { "a", "b" } }, "a")
            bad({ enum = { "a", "b" } }, "c")
            bad({ type = "integer", minimum = 1 }, 0)
        end)
        test.it("reads boolean schemas", function()
            ok({ type = "object", properties = { x = true } }, { x = 5 })
            bad({ type = "object", properties = { x = false } }, { x = 5 })
        end)
        test.it("leaves scalars alone", function()
            ok({ type = "string" }, "x")
            bad({ type = "string" }, 5)
            bad({ type = "object" }, "x")
            bad({ type = "array" }, 5)
        end)
        test.it("treats non-empty values strictly", function()
            bad({ type = "array" }, { a = 1 })
            bad({ type = "object" }, { 1, 2 })
        end)
        test.it("accepts schemas decoded from JSON text", function()
            local decoded = json.decode('{"type":"object","properties":{"v":{},"list":{"type":"array"}},"required":["v"]}') :: types.JsonObject
            ok(decoded, { v = 1, list = {} })
            bad(decoded, { list = {} })
        end)
        test.it("names the value in its error", function()
            local err = shape.check(shape.tolerant({ type = "string" }), 5, "the probe")
            test.is_true(tostring(err):find("the probe", 1, true) ~= nil)
            test.eq((err :: error):kind(), errors.INVALID)
        end)
    end)

    test.describe("merge edges", function()
        test.it("copies deeply", function()
            local source = { a = { b = { 1 } } }
            local copied = declaration.copy(source)
            copied.a.b[1] = 2
            test.eq(source.a.b[1], 1)
        end)
        test.it("keeps entries without a key out of a merge", function()
            local out = assert(declaration.merge_list({ { name = "a" } } :: { Named }, { {} :: Named }, key))
            test.eq(#out, 1)
        end)
        test.it("passes merge errors through", function()
            local _, err = declaration.merge_list({ { name = "a" } } :: { Named }, { { name = "a" } } :: { Named }, key, function(_p: Named, _n: Named): (Named?, error?)
                return nil, errors.new({ kind = errors.INVALID, message = "no" })
            end)
            test.eq((err :: error):kind(), errors.INVALID)
        end)
        test.it("merges a named entry through the callback", function()
            local out = assert(declaration.merge_list({ { name = "a" } } :: { Named }, { { name = "a" } } :: { Named }, key, function(_p: Named, n: Named): (Named?, error?)
                return { name = n.name .. "!" }, nil
            end))
            test.eq(out[1].name, "a!")
        end)
        test.it("removes nothing for no names", function()
            test.eq(#assert(declaration.remove_from("x", { { name = "a" } } :: { Named }, nil, key)), 1)
            test.eq(#assert(declaration.remove_from("x", nil, nil, key)), 0)
        end)
        test.it("reports nothing between identical attribute sets", function()
            local f = attribute(false)
            test.eq(#changes_of.attribute_changes({ a = f }, { a = f }, { [1] = 3 }), 0)
        end)
        test.it("judges a set of unique on an unused attribute as semantic", function()
            local f = attribute(false)
            local g = attribute(true)
            local changes = changes_of.attribute_changes({ a = f }, { a = g }, {})
            test.eq(changes[1].class, "semantic")
            test.eq(changes_of.attribute_changes({ a = f }, { a = g }, { [1] = 1 })[1].class, "refused")
        end)
    end)


end

return { run = test.run_cases(define) }
