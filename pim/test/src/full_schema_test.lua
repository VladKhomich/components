-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local fixture = require("fixture")
local json = require("json")
local registry = require("registry")
local scoped = require("scoped")
local sql = require("sql")
local steps = require("steps")
local test = require("test")
local time = require("time")
local types = require("types")
local catalog_fixture = require("catalog_fixture")

type Map = { [string]: unknown }
local TYPE = "kickside.pim.types:"
local ROOT, BRANCH, LEAF = "RIDGE", "RIDGE-OAK", "RIDGE-OAK-42"
local EN = { channel = "web", locale = "en", market = "us" }
local DE = { channel = "retail", locale = "de", market = "eu" }
local AT = { channel = "retail", locale = "de-at", market = "eu" }
local TEXT = "Straße Café العربية 🥾"
local PLUGIN = "app:full_schema_plugin"
local STATE_PLUGIN = "app:state_plugin"

local function call(h: fixture.Handle, op: string, request: unknown): Map
    local out, err = h.call(op, request)
    assert(out and not err, op .. ": " .. tostring(err) .. " " .. json.encode(err and err:details() or {}))
    return out :: Map
end

local function refused(h: fixture.Handle, op: string, request: unknown, kind: string, code: string?): error
    local out, err = h.call(op, request)
    test.is_nil(out)
    local problem = assert(err)
    test.eq(problem:kind(), kind, tostring(problem))
    if code then test.eq(problem:details().code, code, tostring(problem)) end
    return problem
end

local function catalog(session: scoped.Session?): fixture.Handle
    local h = session and scoped.catalog(session, true) or fixture.catalog({ bare = true })
    local declaration = assert(registry.get("app:full_schema")).data
    local request = { declaration = declaration, expected_generation = 1 }
    local plan = call(h, "plan_schema", request) :: types.SchemaPlanResult
    test.eq(plan.class, "additive")
    test.eq(#plan.refused, 0)
    test.eq(call(h, "apply_schema", request).generation, 2)
    local terms = call(h, "apply", { items = {
        { term = { vocabulary = "categories", code = "goods" }, labels = { en = "Goods" } },
        { term = { vocabulary = "categories", code = "boots" }, parent = "goods", labels = { en = "Boots", de = "Stiefel" } },
        { term = { vocabulary = "categories", code = "old" }, parent = "goods", retired = true },
        { term = { vocabulary = "finishes", code = "oak" }, labels = { en = "Oak" } },
        { term = { vocabulary = "finishes", code = "ash" }, labels = { en = "Ash" } },
    } })
    test.is_true(terms.applied, json.encode(terms))
    return h
end

local function ref(kind: string, id: string): types.Ref
    return { ref = { kind, id } }
end

local function get(h: fixture.Handle, sku: string, ctx: types.Ctx?): types.GetResult
    return call(h, "get", { product = { sku = sku }, context = ctx }) :: types.GetResult
end

local function edit(h: fixture.Handle, sku: string, patch: Map): types.Outcome
    patch.product = { sku = sku }
    patch.expect_version = get(h, sku).product.version
    return call(h, "apply", { items = { patch } }).outcomes[1] :: types.Outcome
end

local function outcome(result: types.Outcome, expected: string, code: string?)
    test.eq(result.outcome, expected, json.encode(result))
    if code then test.eq(assert(result.findings)[1].code, code, json.encode(result)) end
end

local function create(h: fixture.Handle, sku: string, entries: { types.ValueEntry }?): types.Outcome
    return steps.one(h, { product = { sku = sku }, create = { family = "standalone" }, set = entries })
end

local function tree(h: fixture.Handle)
    local made = call(h, "apply", { items = {
        { product = { sku = ROOT }, create = { family = "model" }, status = "active", set = {
            { attr = "item.name", ctx = { locale = "en" }, value = TEXT },
            { attr = "item.name", ctx = { locale = "de" }, value = "Wanderschuh" },
            { attr = "item.copy", ctx = { channel = "web", locale = "en" }, value = "<p>Waterproof</p>" },
            { attr = "item.copy", ctx = { channel = "retail", locale = "de" }, value = "<p>Wasserdicht</p>" },
            { attr = "item.category", value = "boots" },
        } },
        { product = { sku = BRANCH }, create = { parent = { sku = ROOT } }, status = "active",
            set = { { attr = "item.finish", value = "oak" } } },
        { product = { sku = LEAF }, create = { parent = { sku = BRANCH } }, status = "active",
            set = { { attr = "item.size", value = 42 }, { attr = "item.identifier", value = "Boot-42" } } },
    } })
    test.is_true(made.applied, json.encode(made))
end

local function query(h: fixture.Handle, attr: string, op: string, value: unknown): { types.QueryItem }
    return steps.query(h, { where = { field = attr, op = op, value = value } }).items
end

local function release(h: fixture.Handle, sku: string, channels: { string }): types.Outcome
    return call(h, "release", { items = { { product = { sku = sku }, channels = channels,
        expect_version = get(h, sku).product.version } } }).outcomes[1] :: types.Outcome
end

local function snapshot(h: fixture.Handle, id: string?): types.ReleaseRecord
    return call(h, "get_release", { release_id = assert(id) }).release :: types.ReleaseRecord
end

local function seed_depot(id: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("CREATE TABLE IF NOT EXISTS pim_test_locations (id TEXT PRIMARY KEY, label TEXT NOT NULL, hidden INTEGER NOT NULL DEFAULT 0)", {}))
    assert(db:execute("INSERT INTO pim_test_locations (id, label) VALUES ($1, $2)", { id, "Depot" }))
    db:release()
end

local function values_and_indexes()
    test.it("round-trips every form, catalog layout, scoped values and index kinds", function()
        local h = catalog()
        seed_depot(h.id)
        local schema = call(h, "get_schema", {}) :: types.SchemaView
        local builtins: { [string]: boolean } = {}
        for _, attr in pairs(schema.attributes) do builtins[attr.type] = true end
        for _, option in ipairs(call(h, "schema_options", {}).types) do
            if option.id:sub(1, #TYPE) == TYPE then
                test.is_true(builtins[option.id], option.id)
            end
        end
        test.eq(schema.attributes["item.name"].width, "quarter")
        test.eq(schema.attributes["item.copy"].width, "full")
        test.eq(schema.attributes["item.price"].width, "third")
        test.eq(schema.attributes["item.weight"].width, "half")
        test.eq(schema.declaration.aspects[1].attributes[1].code, "name")
        test.eq(table.concat(schema.attributes["item.market_copy"].scope, ","), "channel,locale,market")
        test.eq(schema.attributes["quality.stamp"].plugin, PLUGIN)
        test.eq(schema.attributes["item.price"].config.currency, "EUR")
        test.is_true(schema.scopes["app:stock_scope"])
        local target = assert(create(h, "TARGET").product_id)
        local made = create(h, "PRODUCT", {
            { attr = "item.name", ctx = { locale = "en" }, value = TEXT },
            { attr = "item.copy", ctx = { channel = "web", locale = "en" }, value = "<p>Waterproof 🥾</p>" },
            { attr = "item.label", ctx = { channel = "web" }, value = "Online" },
            { attr = "item.market_copy", ctx = EN, value = "US only" },
            { attr = "item.identifier", value = "Straße-١" },
            { attr = "item.rank", value = -9007199254740991 },
            { attr = "item.fraction", value = "0.000000000001" },
            { attr = "item.weight", value = "1 lb" },
            { attr = "item.price", value = "12.3400" },
            { attr = "item.introduced", value = "0001-01-01" },
            { attr = "item.changed_at", value = "9999-12-31T23:59:59.999999999Z" },
            { attr = "item.category", value = "boots" },
            { attr = "item.finishes", value = { "oak", "ash", "oak" } },
            { attr = "item.related", value = ref("product", target) },
            { attr = "item.depot", value = ref("app.location", h.id) },
            { attr = "item.packages", value = { { title = "Set", aliases = { "z", "a", "z" },
                details = { targets = { ["term/~"] = ref("term", "categories:boots"), owner = ref("component", h.id) } } } } },
            { attr = "quality.stamp", value = " a b c " },
        })
        outcome(made, "created")
        local got = get(h, "PRODUCT", EN).values
        test.eq(got["item.name"].value, TEXT)
        test.eq(got["item.copy"].value, "<p>Waterproof 🥾</p>")
        test.eq(got["item.label"].value, "Online")
        test.eq(get(h, "PRODUCT", DE).values["item.label"].value, "Standard")
        test.eq(got["item.market_copy"].value, "US only")
        test.eq(get(h, "PRODUCT", DE).values["item.market_copy"].state, "absent")
        test.eq(got["item.identifier"].value, "Straße-١")
        test.eq(got["item.rank"].value, -9007199254740991)
        test.eq(got["item.fraction"].value.m, 1)
        test.eq(got["item.fraction"].value.e, -12)
        test.eq(got["item.weight"].value.u, "lb")
        test.eq(got["item.weight"].value.v.m, 1)
        test.eq(got["item.price"].value.m, 1234)
        test.eq(got["item.price"].value.e, -2)
        test.eq(got["item.enabled"].value, false)
        test.eq(got["item.enabled"].state, "default")
        test.eq(got["item.introduced"].value, "0001-01-01")
        test.eq(got["item.changed_at"].value, "9999-12-31T23:59:59.999999999Z")
        test.eq(got["item.category"].value.ref[2], "categories:boots")
        test.eq(#got["item.finishes"].value, 2)
        test.eq(got["item.finishes"].value[1].ref[2], "finishes:ash")
        test.eq(got["item.finishes"].value[2].ref[2], "finishes:oak")
        test.eq(got["item.related"].value.ref[2], target)
        test.eq(got["item.depot"].value.ref[2], h.id)
        test.eq(table.concat(got["item.packages"].value[1].aliases, ","), "z,a,z")
        test.eq(got["item.packages"].value[1].details.targets.owner.ref[2], h.id)
        test.eq(got["quality.stamp"].value, "ABC")
        outcome(steps.set(h, "PRODUCT", "quality.stamp", "a b"), "invalid", "wrong_length")
        test.eq(query(h, "item.identifier", "eq", "STRASSE-١")[1].sku, "PRODUCT")
        test.eq(query(h, "item.rank", "lt", 0)[1].sku, "PRODUCT")
        test.eq(query(h, "item.weight", "eq", "453.59237 g")[1].sku, "PRODUCT")
        test.eq(query(h, "item.finishes", "has", "oak")[1].sku, "PRODUCT")
        test.eq(query(h, "item.price", "gte", "12.34")[1].sku, "PRODUCT")
        test.eq(query(h, "item.depot", "eq", ref("app.location", h.id))[1].sku, "PRODUCT")
        test.eq(steps.query(h, { text = "waterproof STRASSE العربية" }).items[1].sku, "PRODUCT")
        test.eq(steps.count(h, { text = "CAFE" }), 0)
        test.eq(steps.query(h, { text = "CAFÉ" }).items[1].sku, "PRODUCT")
        local links = call(h, "list_links", { kind = "term", target = "categories:boots" }).items :: { types.LinkRow }
        for _, row in ipairs(links) do
            if row.attribute == "item.packages" then
                test.eq(row.path, "0/details/targets/term~1~0")
                return
            end
        end
        error("nested reference did not reach the reverse index")
    end)

    test.it("keeps empty, cleared, absent and default values distinct", function()
        local h = catalog()
        outcome(create(h, "EMPTY"), "created")
        local got = get(h, "EMPTY", EN).values
        test.eq(got["item.copy"].state, "absent")
        test.eq(got["item.label"].state, "default")
        outcome(steps.set(h, "EMPTY", "item.label", "", { channel = "web" }), "updated")
        outcome(steps.set(h, "EMPTY", "item.annotations", {}), "updated")
        outcome(edit(h, "EMPTY", { clear = { { attr = "item.label", ctx = { channel = "web" } } } }), "updated")
        got = get(h, "EMPTY", EN).values
        test.eq(got["item.label"].state, "cleared")
        test.is_nil(got["item.label"].value)
        test.eq(got["item.annotations"].state, "own")
        test.eq(#(got["item.annotations"].value :: { unknown }), 0)
        outcome(edit(h, "EMPTY", { unset = { { attr = "item.label", ctx = { channel = "web" } } } }), "updated")
        test.eq(get(h, "EMPTY", EN).values["item.label"].value, "Standard")
        outcome(steps.set(h, "EMPTY", "item.label", nil, { channel = "web" }), "invalid")
        test.eq(get(h, "EMPTY", EN).values["item.label"].state, "default")
    end)

    test.it("rejects explicit JSON null and a missing value while clear and unset remain distinct", function()
        local h = catalog()
        outcome(create(h, "HTTP-NULL"), "created")
        local ui = scoped.member()
        call(h, "grant", { subject_id = ui.id, mask = 3 })
        for _, suffix in ipairs({ ',"value":null', "" }) do
            local body = '{"items":[{"product":{"sku":"HTTP-NULL"},"expect_version":1,"set":[{"attr":"item.spare"' .. suffix .. '}]}]}'
            local reply = ui.raw("POST", "/" .. h.id .. "/apply", body)
            test.eq(reply.status, 200, json.encode(reply.body))
            test.is_false(reply.body.data.applied)
            outcome(reply.body.data.outcomes[1] :: types.Outcome, "invalid")
            test.eq(get(h, "HTTP-NULL").values["item.spare"].state, "absent")
        end
        outcome(steps.set(h, "HTTP-NULL", "item.spare", ""), "updated")
        test.eq(get(h, "HTTP-NULL").values["item.spare"].value, "")
        outcome(edit(h, "HTTP-NULL", { clear = { { attr = "item.spare" } } }), "updated")
        test.eq(get(h, "HTTP-NULL").values["item.spare"].state, "cleared")
        outcome(edit(h, "HTTP-NULL", { unset = { { attr = "item.spare" } } }), "updated")
        test.eq(get(h, "HTTP-NULL").values["item.spare"].state, "absent")
        outcome(steps.set(h, "HTTP-NULL", "item.spare", "x" .. string.char(0) .. "y"), "invalid")
    end)

    test.it("uses Unicode folding for unique identifiers, SKU prefixes and search across contexts", function()
        local h = catalog()
        outcome(create(h, "Straße-🥾", {
            { attr = "item.identifier", value = "Σtraße" },
            { attr = "item.name", ctx = { locale = "en" }, value = "Café العربية 👩🏽‍🔬" },
            { attr = "item.spare", value = "Café" },
        }), "created")
        outcome(create(h, "Straße-🥾"), "conflict")
        outcome(create(h, "OTHER", { { attr = "item.identifier", value = "ςTRASSE" } }), "conflict")
        test.eq(query(h, "item.identifier", "eq", "σtrasse")[1].sku, "Straße-🥾")
        test.eq(steps.query(h, { text = "STRASSE-" }).items[1].sku, "Straße-🥾")
        test.eq(steps.query(h, { text = "CAFÉ العربية" }).items[1].sku, "Straße-🥾")
        test.eq(steps.count(h, { text = "CAFE" }), 0)
        test.eq(steps.count(h, { text = "🥾" }), 0)
        test.eq(get(h, "Straße-🥾").values["item.spare"].value, "Café")
    end)

    test.it("rolls back an atomic conflict and keeps unrelated items in independent mode", function()
        local h = catalog()
        local items: { types.ApplyItem } = {
            { product = { sku = "FIRST" }, create = { family = "standalone" },
                set = { { attr = "item.identifier", value = "Straße" } } },
            { product = { sku = "SECOND" }, create = { family = "standalone" },
                set = { { attr = "item.identifier", value = "STRASSE" } } },
            { product = { sku = "FIRST" }, create = { family = "standalone" } },
            { product = { sku = "THIRD" }, create = { family = "standalone" } },
        }
        local atomic = call(h, "apply", { items = items, mode = "atomic" }) :: types.ApplyResult
        test.is_false(atomic.applied)
        outcome(atomic.outcomes[2], "conflict")
        outcome(atomic.outcomes[3], "conflict")
        test.eq(steps.count(h, { family = "standalone" }), 0)
        local independent = call(h, "apply", { items = items, mode = "independent" }) :: types.ApplyResult
        test.is_true(independent.applied)
        outcome(independent.outcomes[1], "created")
        outcome(independent.outcomes[2], "conflict")
        outcome(independent.outcomes[3], "conflict")
        outcome(independent.outcomes[4], "created")
        test.eq(steps.count(h, { family = "standalone" }), 2)
        test.eq(query(h, "item.identifier", "eq", "strasse")[1].sku, "FIRST")
    end)
end

local function boundaries()
    test.it("checks numeric endpoints, precision, canonical units and conversion rounding", function()
        local h = catalog()
        outcome(create(h, "NUMBERS"), "created")
        local cases: { { attr: string, good: unknown, bad: unknown } } = {
            { attr = "item.rank", good = 9007199254740991, bad = 9007199254740992 },
            { attr = "item.rank", good = -9007199254740991, bad = -9007199254740992 },
            { attr = "item.fraction", good = { m = 999999999999999, e = 12 }, bad = { m = 1, e = 13 } },
            { attr = "item.fraction", good = "-0.000000000001", bad = "0.0000000000001" },
            { attr = "item.fraction", good = { m = 999999999999999, e = -12 }, bad = "999999999999999.1" },
            { attr = "item.weight", good = "10 kg", bad = "10.001 kg" },
            { attr = "item.weight", good = "-0.005 g", bad = "1 oz" },
            { attr = "item.price", good = { m = 922337203685477, e = 2 }, bad = { m = 922337203685478, e = 2 } },
        }
        for _, case in ipairs(cases) do
            outcome(steps.set(h, "NUMBERS", case.attr, case.good), "updated")
            local before = get(h, "NUMBERS")
            outcome(steps.set(h, "NUMBERS", case.attr, case.bad), "invalid")
            local after = get(h, "NUMBERS")
            test.eq(after.product.version, before.product.version)
            test.eq(json.encode(after.values[case.attr]), json.encode(before.values[case.attr]))
        end
        test.eq(query(h, "item.weight", "eq", "-0.01 g")[1].sku, "NUMBERS")
    end)

    test.it("keeps decimal strings exact when excess trailing zeros reduce into range", function()
        local h = catalog()
        outcome(create(h, "PRECISION"), "created")
        outcome(steps.set(h, "PRECISION", "item.fraction", "999999999999999000000000000"), "updated")
        local value = get(h, "PRECISION").values["item.fraction"].value
        test.eq(value.m, 999999999999999)
        test.eq(value.e, 12)
        outcome(steps.set(h, "PRECISION", "item.fraction", "0.000000000001000000000000000000000"), "updated")
        test.eq(get(h, "PRECISION").values["item.fraction"].value.e, -12)
    end)

    test.it("accepts extreme calendar dates and UTC instants across DST transitions", function()
        local h = catalog()
        outcome(create(h, "DATES"), "created")
        for _, date in ipairs({ "0001-01-01", "1582-10-04", "2000-02-29", "9999-12-31" }) do
            outcome(steps.set(h, "DATES", "item.introduced", date), "updated")
            test.eq(query(h, "item.introduced", "eq", date)[1].sku, "DATES")
        end
        for _, date in ipairs({ "1900-02-29", "9999-13-01", "2024-03-00" }) do
            outcome(steps.set(h, "DATES", "item.introduced", date), "invalid")
        end
        for _, instant in ipairs({ "0001-01-01T00:00:00Z", "2024-03-10T06:59:59Z", "2024-03-10T07:00:00Z",
            "2024-11-03T05:30:00Z", "2024-11-03T06:30:00Z", "9999-12-31T23:59:59Z" }) do
            outcome(steps.set(h, "DATES", "item.changed_at", instant), "updated")
            test.eq(query(h, "item.changed_at", "eq", instant)[1].sku, "DATES")
        end
        for _, invalid in ipairs({ "2024-03-10T02:30:00", "2024-11-03T01:30:00-04:00",
            "2024-11-03T01:30:00-05:00", "2024-11-03T06:30:00+00:00", "2024-11-03T06:30:00.Z" }) do
            outcome(steps.set(h, "DATES", "item.changed_at", invalid), "invalid")
        end
    end)

    test.it("indexes all admitted fractional second digits without collapsing neighboring instants", function()
        local h = catalog()
        local field = "item.changed_at"
        local earlier = "2024-11-03T05:30:00.1234567891Z"
        local later = "2024-11-03T05:30:00.1234567892Z"
        outcome(create(h, "EARLY", { { attr = field, value = earlier } }), "created")
        outcome(create(h, "LATE", { { attr = field, value = later } }), "created")
        local equal = query(h, field, "eq", earlier)
        test.eq(#equal, 1)
        test.eq(equal[1].sku, "EARLY")
        test.eq(query(h, field, "eq", "2024-11-03T05:30:00.12345678910Z")[1].sku, "EARLY")
        local after = query(h, field, "gt", earlier)
        test.eq(#after, 1)
        test.eq(after[1].sku, "LATE")
    end)

    test.it("enforces SKU, key, document and collection budgets on stored writes", function()
        local h = catalog()
        outcome(create(h, ""), "invalid")
        outcome(create(h, string.rep("é", 64)), "created")
        outcome(create(h, string.rep("é", 64) .. "x"), "invalid")
        outcome(create(h, "BUDGET"), "created")
        outcome(steps.set(h, "BUDGET", "item.identifier", string.rep("é", 128)), "updated")
        outcome(steps.set(h, "BUDGET", "item.identifier", string.rep("é", 128) .. "x"), "invalid")
        local many: { string } = {}
        for i = 1, 1000 do many[i] = "item" .. i end
        outcome(steps.set(h, "BUDGET", "item.annotations", many), "updated")
        many[1001] = "excess"
        outcome(steps.set(h, "BUDGET", "item.annotations", many), "invalid")
        test.eq(#(get(h, "BUDGET").values["item.annotations"].value :: { unknown }), 1000)
        local key = string.rep("x", 262144)
        outcome(steps.set(h, "BUDGET", "item.spare", key), "invalid")
        outcome(steps.set(h, "BUDGET", "item.spare", key:sub(1, 250000)), "updated")
        test.eq(#(get(h, "BUDGET").values["item.spare"].value :: string), 250000)
    end)

    test.it("accepts 500 items per apply, refuses 501 and pages terms across the boundary", function()
        local h = catalog()
        local items: { types.ApplyItem } = {}
        for i = 1, 501 do
            items[i] = { term = { vocabulary = "finishes", code = "oak" } }
        end
        refused(h, "apply", { items = items }, errors.INVALID)
        table.remove(items)
        local first = call(h, "apply", { items = items }) :: types.ApplyResult
        test.is_true(first.applied, json.encode(first.outcomes[1]))
        test.eq(#first.outcomes, 500)
        for _, result in ipairs(first.outcomes) do outcome(result, "unchanged") end
        for start = 1, 501, 100 do
            local terms: { types.ApplyItem } = {}
            for i = start, math.min(start + 99, 501) do
                terms[#terms + 1] = { term = { vocabulary = "finishes", code = string.format("batch-%03d", i) } }
            end
            test.is_true(call(h, "apply", { items = terms }).applied)
        end
        local after: string?
        local n = 0
        repeat
            local page = call(h, "list_terms", { vocabulary = "finishes", limit = 200, after = after }) :: types.ListTermsResult
            for _, term in ipairs(page.terms) do
                if term.code:match("^batch%-") then
                    n = n + 1
                    test.eq(term.code, string.format("batch-%03d", n))
                end
            end
            after = page.next
        until not after
        test.eq(n, 501)
    end)

    test.it("plans the exact field, dimension, member and index caps before allocating a generation", function()
        local h = catalog()
        local base = call(h, "get_schema", {}) :: types.SchemaView
        local total, indexed = 0, 0
        for _, attr in pairs(base.attributes) do
            total = total + 1
            indexed = indexed + #attr.index_contexts
        end
        local fields: { types.AttributeDecl } = {}
        for i = 1, 1000 - total do
            fields[i] = { code = "field_" .. i, type = TYPE .. "text",
                index = i <= 400 - indexed and "text" or nil }
        end
        local req = { declaration = { aspects = { { namespace = "limits", attributes = fields } } } }
        test.eq(call(h, "plan_schema", req).class, "additive")
        fields[401 - indexed].index = "text"
        refused(h, "plan_schema", req, errors.INVALID, "invalid_request")
        fields[401 - indexed].index = nil
        fields[#fields + 1] = { code = "one_more", type = TYPE .. "text" }
        refused(h, "plan_schema", req, errors.INVALID, "invalid_schema")
        local members: { string } = {}
        for i = 1, 64 do members[i] = "m" .. i end
        local dims = { { name = "region", members = members } }
        test.eq(call(h, "plan_schema", { declaration = { dimensions = dims } }).class, "additive")
        members[65] = "excess"
        refused(h, "plan_schema", { declaration = { dimensions = dims } }, errors.INVALID, "invalid_request")
        members[65] = nil
        dims[2] = { name = "extra", members = { "one" } }
        refused(h, "plan_schema", { declaration = { dimensions = dims } }, errors.INVALID, "invalid_request")
        test.eq(call(h, "get_schema", {}).schema_generation, 2)
    end)
end

local function hierarchy_and_references()
    test.it("changes an axis with live children, recomputes inherited indexes and protects parents", function()
        local h = catalog()
        tree(h)
        local leaf = get(h, LEAF, AT)
        test.eq(leaf.product.level, 2)
        test.eq(leaf.values["item.finish"].value.ref[2], "finishes:oak")
        test.eq(leaf.values["item.finish"].owner, get(h, BRANCH).product.product_id)
        test.eq(leaf.values["item.name"].value, "Wanderschuh")
        test.eq(leaf.values["item.name"].state, "inherited")
        test.eq(leaf.values["item.name"].ctx, "locale=de")
        test.is_nil(get(h, ROOT).values["item.size"])
        local report = call(h, "explain", { product = { sku = ROOT }, attr = "item.size" })
        test.eq(report.resolution.state, "not_applicable")
        outcome(steps.set(h, LEAF, "item.name", "Leaf override", { locale = "de-at" }), "invalid")
        outcome(steps.set(h, ROOT, "item.name", "Österreichischer Schuh", { locale = "de-at" }), "updated")
        test.eq(get(h, LEAF, AT).values["item.name"].value, "Österreichischer Schuh")
        outcome(edit(h, ROOT, { clear = { { attr = "item.name", ctx = { locale = "de-at" } } } }), "updated")
        test.eq(get(h, LEAF, AT).values["item.name"].state, "cleared")
        outcome(edit(h, ROOT, { unset = { { attr = "item.name", ctx = { locale = "de-at" } } } }), "updated")
        test.eq(get(h, LEAF, AT).values["item.name"].value, "Wanderschuh")
        outcome(steps.set(h, BRANCH, "item.finish", "ash"), "updated")
        test.eq(query(h, "item.finish", "eq", "ash")[1].sku, LEAF)
        test.eq(#query(h, "item.finish", "eq", "oak"), 0)
        test.eq(get(h, LEAF).product.product_id, leaf.product.product_id)
        outcome(edit(h, ROOT, { delete = true }), "invalid")
        outcome(edit(h, BRANCH, { delete = true }), "invalid")
        outcome(steps.one(h, { product = { sku = "DEEP" }, create = { parent = { sku = LEAF } } }), "invalid")
        outcome(steps.one(h, { product = { sku = "DUP" }, create = { parent = { sku = BRANCH } },
            set = { { attr = "item.size", value = 42 } } }), "conflict")
        outcome(edit(h, LEAF, { delete = true }), "updated")
        outcome(edit(h, BRANCH, { delete = true }), "updated")
        outcome(steps.one(h, { product = { id = leaf.product.product_id }, expect_version = "any", restore = true }), "invalid")
        outcome(edit(h, ROOT, { delete = true }), "updated")
    end)

    test.it("refuses missing, retired and cross-catalog references and term parent cycles", function()
        local h = catalog()
        local foreign = fixture.catalog({ bare = true })
        local other = assert(steps.one(foreign, { product = { sku = "SAME-SKU" }, create = {} }).product_id)
        outcome(create(h, "SAME-SKU"), "created")
        outcome(steps.set(h, "SAME-SKU", "item.related", ref("product", other)), "invalid", "invalid_reference")
        outcome(steps.set(h, "SAME-SKU", "item.category", "missing"), "invalid", "invalid_reference")
        outcome(steps.set(h, "SAME-SKU", "item.category", "old"), "invalid")
        outcome(steps.set(h, "SAME-SKU", "item.category", ref("term", "finishes:oak")), "invalid")
        outcome(steps.set(h, "SAME-SKU", "item.depot", ref("app.location", "schema-missing")), "invalid", "invalid_reference")
        outcome(steps.one(h, { term = { vocabulary = "categories", code = "goods" }, parent = "boots" }), "invalid")
        outcome(steps.one(h, { term = { vocabulary = "categories", code = "goods" }, retired = true }), "invalid")
        outcome(steps.one(h, { term = { vocabulary = "categories", code = "new" }, parent = "old" }), "invalid")
        local terms = call(h, "list_terms", { vocabulary = "categories", parent = "goods", retired = true }) :: types.ListTermsResult
        test.eq(#terms.terms, 2)
        test.eq(terms.terms[1].code, "boots")
        test.eq(terms.terms[2].code, "old")
        test.is_true(terms.terms[2].retired)
        local local_id = get(h, "SAME-SKU").product.product_id
        outcome(steps.set(h, "SAME-SKU", "item.related", ref("product", local_id)), "updated")
        outcome(edit(h, "SAME-SKU", { delete = true }), "updated")
        outcome(steps.one(h, { product = { id = local_id }, expect_version = "any", restore = true }), "updated")
        test.eq(get(h, "SAME-SKU").values["item.related"].value.ref[2], local_id)
        local peer = assert(create(h, "PEER", { { attr = "item.related", value = ref("product", local_id) } }).product_id)
        outcome(steps.set(h, "SAME-SKU", "item.related", ref("product", peer)), "updated")
        outcome(edit(h, "SAME-SKU", { delete = true }), "invalid")
        outcome(edit(h, "PEER", { delete = true }), "invalid")
        outcome(edit(h, "PEER", { unset = { { attr = "item.related" } } }), "updated")
        outcome(edit(h, "SAME-SKU", { delete = true }), "updated")
    end)

    test.it("resolves readable component targets and captures their release labels", function()
        local h = catalog()
        local other = fixture.catalog({ bare = true })
        local function package_at(id: string): unknown
            return { { details = { targets = { owner = ref("component", id) } } } }
        end
        outcome(create(h, "OWNER", { { attr = "item.category", value = "boots" } }), "created")
        outcome(steps.set(h, "OWNER", "item.packages", package_at(other.id)), "invalid", "invalid_reference")
        call(other, "grant", { subject_id = h.actor:id(), mask = 1 })
        outcome(steps.set(h, "OWNER", "item.packages", package_at(other.id)), "updated")
        local referenced = call(h, "list_links", { kind = "component", target = other.id }).items :: { types.LinkRow }
        test.eq(#referenced, 1)
        test.eq(referenced[1].sku, "OWNER")
        local released = release(h, "OWNER", { "web" })
        outcome(released, "released")
        test.eq(snapshot(h, released.release_id).snapshot.links["component:" .. other.id].label, "Fixture catalog")
    end)

    test.it("holds a root to its descendant cap and reuses a slot freed in the same apply", function()
        local h = catalog()
        tree(h)
        local function variant(size: integer): types.ApplyItem
            return { product = { sku = "CAP-" .. size }, create = { parent = { sku = BRANCH } },
                set = { { attr = "item.size", value = size } } }
        end
        for first = 100, 2097, 125 do
            local batch: { types.ApplyItem } = {}
            for size = first, math.min(first + 124, 2097) do batch[#batch + 1] = variant(size) end
            local result = call(h, "apply", { items = batch }) :: types.ApplyResult
            test.is_true(result.applied, json.encode(result.outcomes[1]))
            test.eq(result.outcomes[#batch].outcome, "created")
        end
        local req = { root = { sku = ROOT }, count = true, limit = 1 }
        test.eq(steps.query(h, req).total, 1999)
        outcome(steps.one(h, variant(2098)), "invalid")
        local made = call(h, "apply", { items = {
            { product = { sku = LEAF }, expect_version = get(h, LEAF).product.version, delete = true },
            variant(2098),
            variant(2099),
        }, mode = "independent" }) :: types.ApplyResult
        outcome(made.outcomes[1], "updated")
        outcome(made.outcomes[2], "created")
        outcome(made.outcomes[3], "invalid")
        test.eq(steps.query(h, req).total, 1999)
        test.eq(get(h, "CAP-2098").values["item.size"].value, 2098)
    end)

    test.it("refuses a fourth nested record and a third variant level in schema review", function()
        local h = catalog()
        local raw = call(h, "get_schema", {}) :: types.SchemaView
        local record = steps.copy(raw.attributes["item.packages"].config) :: types.AttributeConfig
        record.members.details.members.targets.members.extra = { form = "record", members = { title = { form = "text" } } }
        refused(h, "plan_schema", { declaration = { aspects = { { namespace = "item",
            attributes = { { code = "too_deep", type = TYPE .. "record", config = record } } } } } }, errors.INVALID)
        local family = steps.copy(raw.declaration.families[1]) :: types.FamilyDecl
        family.variation[3] = { axes = { "item.rank" } }
        refused(h, "plan_schema", { declaration = { families = { family } } }, errors.INVALID)
    end)

    test.it("accepts the deepest term chain and refuses another parent edge", function()
        local h = catalog()
        local items: { types.ApplyItem } = {}
        for i = 0, 64 do
            items[#items + 1] = { term = { vocabulary = "categories", code = "depth-" .. i },
                parent = i > 0 and "depth-" .. (i - 1) or nil }
        end
        test.is_true(call(h, "apply", { items = items }).applied)
        outcome(steps.one(h, { term = { vocabulary = "categories", code = "depth-65" }, parent = "depth-64" }), "invalid")
        local leaf = call(h, "list_terms", { vocabulary = "categories", parent = "depth-63" }) :: types.ListTermsResult
        test.eq(leaf.terms[1].code, "depth-64")
    end)
end

local function impact(plan: types.SchemaPlanResult, code: string, what: string, class: string)
    for _, change in ipairs(plan.changes) do
        if change.code == code and change.what == what then
            test.eq(change.class, class)
            return
        end
    end
    error("schema review omitted " .. code .. " " .. what .. ": " .. json.encode(plan.changes))
end

local function schema_apply(h: fixture.Handle, decl: unknown): types.SchemaResult
    local generation = call(h, "get_schema", {}).schema_generation
    local req = { declaration = decl, expected_generation = generation }
    local plan = call(h, "plan_schema", req) :: types.SchemaPlanResult
    local applied = call(h, "apply_schema", req) :: types.SchemaResult
    test.eq(applied.generation, generation + 1)
    test.eq(applied.class, plan.class)
    steps.rebuilt(h)
    return applied
end

local function schema_evolution()
    test.it("reviews used-field retyping, cardinality and scope changes before refusing each write", function()
        local h = catalog()
        tree(h)
        outcome(steps.set(h, ROOT, "item.spare", "authored"), "updated")
        local mutations: { { what: string, field: types.AttributeDecl } } = {
            { what = "form", field = { code = "spare", type = TYPE .. "integer" } },
            { what = "cardinality", field = { code = "spare", type = TYPE .. "text", cardinality = "list" } },
            { what = "scope", field = { code = "spare", type = TYPE .. "text", scope = { "locale" } } },
        }
        for _, case in ipairs(mutations) do
            local req = { expected_generation = 2, declaration = { aspects = { { namespace = "item", attributes = { case.field } } } } }
            local plan = call(h, "plan_schema", req) :: types.SchemaPlanResult
            test.eq(plan.class, "refused")
            impact(plan, "item.spare", case.what, "refused")
            test.is_true(#plan.refused > 0)
            local err = refused(h, "apply_schema", req, errors.INVALID, "migration_required")
            test.is_true(#err:details().changes > 0)
            test.eq(call(h, "get_schema", {}).schema_generation, 2)
            test.eq(get(h, LEAF).values["item.spare"].value, "authored")
        end
        local req = { declaration = { dimensions = {
            { name = "locale", members = { "en", "de" } },
        } }, expected_generation = 2 }
        local plan = call(h, "plan_schema", req) :: types.SchemaPlanResult
        test.eq(plan.class, "refused")
        test.is_true(#plan.refused > 0)
        refused(h, "apply_schema", req, errors.INVALID, "migration_required")
        test.eq(get(h, LEAF, AT).values["item.name"].value, "Wanderschuh")
    end)

    test.it("reports named impacts, preserves field identity on rename and recomputes readiness", function()
        local h = catalog()
        tree(h)
        outcome(steps.set(h, ROOT, "item.spare", "keep this value"), "updated")
        local schema = call(h, "get_schema", {}) :: types.SchemaView
        local id = schema.attributes["item.spare"].id
        local family = steps.copy(schema.declaration.families[1]) :: types.FamilyDecl
        test.eq(family.code, "model")
        local requirements = assert(family.requirements)
        requirements[1].require[#requirements[1].require + 1] = "item.certification"
        local decl = {
            aspects = { { namespace = "item", attributes = {
                { id = id, code = "notes", type = TYPE .. "text" },
                { code = "certification", type = TYPE .. "text" },
            } } },
            families = { family },
        }
        local req = { declaration = decl, expected_generation = 2 }
        local before = get(h, LEAF)
        test.eq(#assert(before.readiness).web_en, 0)
        local plan = call(h, "plan_schema", req) :: types.SchemaPlanResult
        test.eq(plan.class, "semantic")
        impact(plan, "item.notes", "renamed from item.spare", "cosmetic")
        impact(plan, "item.certification", "added", "additive")
        impact(plan, "family model", "requirements", "semantic")
        test.eq(call(h, "get_schema", {}).schema_generation, 2)
        test.eq(call(h, "apply_schema", req).generation, 3)
        steps.rebuilt(h)
        local after = call(h, "get_schema", {}) :: types.SchemaView
        test.eq(after.attributes["item.notes"].id, id)
        test.is_nil(after.attributes["item.spare"])
        test.eq(get(h, LEAF).values["item.notes"].value, "keep this value")
        local findings = assert(get(h, LEAF).readiness).web_en
        test.eq(#findings, 1)
        test.eq(findings[1].attribute, "item.certification")
        test.eq(#assert(get(h, LEAF).readiness).retail_de, 0)
        outcome(release(h, LEAF, { "web" }), "not_ready")
        outcome(steps.set(h, ROOT, "item.certification", "CE"), "updated")
        test.eq(#assert(get(h, LEAF).readiness).web_en, 0)
        local drop = { remove = { attributes = { "item.notes" } } }
        local removal = call(h, "plan_schema", { declaration = drop }) :: types.SchemaPlanResult
        impact(removal, "item.notes", "removed", "semantic")
        schema_apply(h, drop)
        test.is_nil(get(h, LEAF).values["item.notes"])
        test.eq(call(h, "get_schema", { generation = 2 }).attributes["item.spare"].id, id)
    end)

    test.it("keeps release snapshots immutable while term merge and channel removal update live derived state", function()
        local h = catalog()
        tree(h)
        local first = release(h, LEAF, { "web", "retail" })
        outcome(first, "released")
        local old = snapshot(h, first.release_id)
        test.eq(old.generation, 2)
        test.eq(old.snapshot.terms["categories:boots"].en, "Boots")
        outcome(steps.one(h, { term = { vocabulary = "categories", code = "boots" }, retired = true }), "invalid")
        outcome(steps.one(h, { term_merge = { vocabulary = "categories", from = "boots", into = "goods" } }), "updated")
        steps.rebuilt(h)
        test.eq(get(h, LEAF).values["item.category"].value.ref[2], "categories:goods")
        test.eq(query(h, "item.category", "eq", "goods")[1].sku, LEAF)
        test.eq(#query(h, "item.category", "eq", "boots"), 0)
        test.eq(#assert(get(h, LEAF).readiness).web_en, 0)
        local req = { declaration = { remove = { channels = { "retail" } } }, expected_generation = 2 }
        local plan = call(h, "plan_schema", req) :: types.SchemaPlanResult
        impact(plan, "channel retail", "removed", "semantic")
        test.eq(call(h, "apply_schema", req).generation, 3)
        steps.rebuilt(h)
        local second = release(h, LEAF, { "web" })
        outcome(second, "released")
        test.is_true(first.release_id ~= second.release_id)
        local current = snapshot(h, second.release_id)
        test.eq(current.generation, 3)
        test.eq(current.snapshot.terms["categories:goods"].en, "Goods")
        test.is_nil(current.snapshot.terms["categories:boots"])
        test.eq(json.encode(snapshot(h, first.release_id)), json.encode(old))
        local view = get(h, LEAF)
        local publication: Map = {}
        for _, state in ipairs(view.publications) do publication[state.channel] = state.state end
        test.eq(publication.web, "published")
        test.is_true(publication.retail ~= "published")
        local history = call(h, "list_publications", { channel = "retail", limit = 20 })
        test.eq(history.items[1].state, "withdrawn")
    end)

    test.it("recomputes inherited readiness after a term merge changes the checked value", function()
        local h = catalog()
        tree(h)
        local schema = call(h, "get_schema", {}) :: types.SchemaView
        local family = steps.copy(schema.declaration.families[1]) :: types.FamilyDecl
        family.checks = { { check = "app:full_schema_category_check", reads = { "item.category" },
            config = { blocked = "categories:boots" } } }
        schema_apply(h, { families = { family } })
        steps.checked(h)
        local blocked = assert(get(h, LEAF).readiness)
        test.eq(blocked.web_en[1].code, "blocked_category")
        test.eq(blocked.retail_de[1].code, "blocked_category")
        test.eq(steps.count(h, { family = "model", ready = { set = "web_en", value = true } }), 0)
        outcome(steps.one(h, { term_merge = { vocabulary = "categories", from = "boots", into = "goods" } }), "updated")
        steps.rebuilt(h)
        steps.checked(h)
        test.eq(#assert(get(h, LEAF).readiness).web_en, 0)
        test.eq(steps.count(h, { family = "model", ready = { set = "web_en", value = true } }), 1)
        outcome(release(h, LEAF, { "web" }), "released")
    end)

    test.it("refuses stale drafts and preserves the original keyed receipt across generations", function()
        local h = catalog()
        outcome(create(h, "STALE"), "created")
        local v = get(h, "STALE").product.version
        local original = { expected_generation = 2, idempotency = { namespace = "client", key = "prior" },
            items = { { product = { sku = "STALE" }, expect_version = v,
                set = { { attr = "item.rank", value = 7 } } } } }
        local receipt = call(h, "apply", original) :: types.ApplyResult
        outcome(receipt.outcomes[1], "updated")
        outcome(steps.one(h, { product = { sku = "STALE" }, expect_version = v,
            set = { { attr = "item.rank", value = 9 } } }), "conflict", "version_conflict")
        schema_apply(h, { vocabularies = { { code = "new_vocab" } } })
        local err = refused(h, "apply", { expected_generation = 2, mode = "independent", items = {
            { product = { sku = "STALE" }, expect_version = "any", set = { { attr = "item.rank", value = 9 } } },
        } }, errors.CONFLICT, "schema_generation_conflict")
        test.eq(err:details().expected_generation, 2)
        test.eq(err:details().generation, 3)
        local replay = call(h, "apply", original) :: types.ApplyResult
        test.eq(replay.seq, receipt.seq)
        test.is_true(replay.replayed)
        test.eq(get(h, "STALE").values["item.rank"].value, 7)
        test.eq(get(h, "STALE").product.version, v + 1)
    end)

    test.it("keeps concurrent writes when a schema apply replaces the physical index layout", function()
        local h = catalog()
        tree(h)
        local version = get(h, LEAF).product.version
        local schema_request = { expected_generation = 2, declaration = { aspects = {
            { namespace = "item", attributes = { { code = "spare", type = TYPE .. "text", index = "key" } } },
        } } }
        local schema, serr = h.async("apply_schema", schema_request)
        assert(schema, tostring(serr))
        local write_request = { items = {
            { product = { sku = LEAF }, expect_version = version, set = { { attr = "item.size", value = 43 } } },
            { product = { sku = ROOT }, expect_version = "any", set = { { attr = "item.spare", value = "racing write" } } },
        } }
        local write, werr = h.async("apply", write_request)
        assert(write, tostring(werr))
        for _, pending in ipairs({ schema, write }) do
            local deadline = time.after("30s")
            local ready = channel.select({ pending:response():case_receive(), deadline:case_receive() })
            assert(ready.channel ~= deadline, "concurrent command timed out")
        end
        local function resolve(pending, op, request)
            local reply, err = pending:result()
            if err then
                test.eq(err:kind(), errors.CONFLICT)
                test.is_true(err:retryable())
                test.eq(err:details().code, "catalog_changed")
                return assert(h.call(op, request))
            end
            return assert(reply):data()
        end
        test.eq(resolve(schema, "apply_schema", schema_request).generation, 3)
        local applied = resolve(write, "apply", write_request) :: types.ApplyResult
        test.is_true(applied.applied)
        outcome(applied.outcomes[1], "updated")
        outcome(applied.outcomes[2], "updated")
        steps.rebuilt(h)
        test.eq(query(h, "item.spare", "eq", "racing write")[1].sku, LEAF)
        test.eq(query(h, "item.size", "eq", 43)[1].sku, LEAF)
        test.eq(get(h, LEAF).product.version, version + 1)
    end)
end

local function replay_and_extensions()
    test.it("replays supplier and proposal decisions and round-trips a portable import exactly once", function()
        local h = catalog()
        tree(h)
        local request = { sink_op = "upsert", origin = "automation:full-schema", idempotency_key = "supplier-1", config = { source = "supplier" },
            input = { sku = LEAF, seq = 1, set = { { attr = "inventory.stock", value = 12 } } } }
        local first = call(h, "sink", request)
        test.is_true(first.success, json.encode(first))
        test.eq(first.result, "updated")
        local supplied = get(h, LEAF)
        local replay = call(h, "sink", request)
        test.is_true(replay.success)
        test.eq(replay.result, first.result)
        test.eq(replay.dest_ref.product_id, supplied.product.product_id)
        test.eq(replay.dest_ref.product_id, first.dest_ref.product_id)
        local after_replay = get(h, LEAF)
        test.eq(after_replay.product.version, supplied.product.version)
        test.eq(after_replay.values["inventory.stock"].value, 12)
        test.eq(after_replay.values["inventory.stock"].source, "supplier")
        outcome(steps.set(h, LEAF, "inventory.stock", 7), "forbidden")
        local proposal = call(h, "propose", { origin = { type = "agent", id = "copy-editor" }, items = {
            { product = { sku = ROOT }, set = { { attr = "item.name", ctx = { locale = "en" }, value = "New product name" } } },
        } })
        local version = get(h, ROOT).product.version
        local decision = { proposal_id = proposal.proposal_id, decision = "accept" }
        local admitted = call(h, "decide", decision) :: types.DecideResult
        test.eq(admitted.status, "accepted")
        local repeated = call(h, "decide", decision) :: types.DecideResult
        test.eq(repeated.proposal_id, proposal.proposal_id)
        test.eq(repeated.status, "accepted")
        local applied, repeated_apply = assert(admitted.result), assert(repeated.result)
        test.is_true(repeated_apply.applied)
        test.eq(repeated_apply.seq, applied.seq)
        test.eq(repeated_apply.as_of, applied.as_of)
        test.eq(#repeated_apply.outcomes, 1)
        test.eq(repeated_apply.outcomes[1].outcome, "updated")
        test.eq(repeated_apply.outcomes[1].product_id, applied.outcomes[1].product_id)
        test.eq(get(h, ROOT).product.version, version + 1)
        test.eq(get(h, LEAF, EN).values["item.name"].value, "New product name")
        local exported, path = catalog_fixture.export(h.call)
        test.is_true(exported.success)
        local dst = fixture.catalog({ bare = true })
        local imported = catalog_fixture.import(dst.call, path)
        test.is_true(imported.success, json.encode(imported))
        local there = get(dst, LEAF, EN)
        local again = catalog_fixture.import(dst.call, path)
        test.is_true(again.success, json.encode(again))
        local imported_again = get(dst, LEAF, EN)
        test.eq(imported_again.product.product_id, there.product.product_id)
        test.eq(imported_again.product.version, there.product.version)
        test.eq(imported_again.values["inventory.stock"].value, 12)
        test.eq(imported_again.values["inventory.stock"].source, "supplier")
        test.eq(imported_again.values["item.name"].value, "New product name")
    end)

    test.it("serves a declared plugin projection and matches adopted scope rows", function()
        local h = catalog()
        call(h, "apply_schema", { declaration = { plugins = { { use = STATE_PLUGIN } } },
            plugin_configs = { [STATE_PLUGIN] = { marker = "full schema" } } })
        tree(h)
        local db = assert(sql.get("app:db"))
        assert(db:execute([[CREATE TABLE IF NOT EXISTS pim_test_stock
            (catalog_id TEXT NOT NULL, product_id TEXT NOT NULL, location_id TEXT NOT NULL, available INTEGER NOT NULL)]], {}))
        assert(db:execute("INSERT INTO pim_test_stock (catalog_id, product_id, location_id, available) VALUES ($1, $2, $3, $4)",
            { h.id, get(h, LEAF).product.product_id, "WAREHOUSE", 12 }))
        db:release()
        local matched = steps.query(h, { scopes = { { id = "app:stock_scope",
            where = { available = { gt = 10 }, location = { eq = "WAREHOUSE" } } } } })
        test.eq(#matched.items, 1)
        test.eq(matched.items[1].sku, LEAF)
        fixture.await_plugin_job(h, 3)
        local context = call(h, "plugin_context", { plugin = STATE_PLUGIN })
        test.eq(context.lifecycle.state, "ready", json.encode(context.lifecycle))
        test.eq(context.config.marker, "full schema")
        local feed = call(h, "plugin_feed", { plugin = STATE_PLUGIN, kind = "app:state_fold" })
        test.is_nil(feed.gap)
        test.is_true(feed.done)
        test.eq(feed.config.marker, "full schema")
    end)
end

local function define()
    test.describe("full schema contract", values_and_indexes)
    test.describe("full schema boundaries", boundaries)
    test.describe("full schema hierarchy and references", hierarchy_and_references)
    test.describe("full schema evolution", schema_evolution)
    test.describe("full schema integrations", replay_and_extensions)
end

return { run = test.run_cases(define) }
