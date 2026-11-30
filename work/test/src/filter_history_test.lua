-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixtures = require("filter_fixture")
local fixture = require("fixture")
local steps = require("steps")
local filter = require("filter")
local clock = require("clock")
local time = require("time")

type Map = { [string]: unknown }

local function was(conditions: Map): Map
    conditions.field = conditions.field or "color"
    return { history = conditions }
end

local function history(): (fixtures.Fixture, string, string, string, string)
    local d = fixtures.declaration()
    d.fields[1].track = false
    local b = fixture.board({ declaration = d })
    local t = fixtures.table({ {}, {}, {}, { size = 40 }, { color = "moss" }, { color = "dark" }, {}, {} }, b)
    steps.call(b, "apply_schema", { declaration = { fields = { { code = "color", form = "text", index = "key", track = true } } } })
    local r = t.items
    local writer, id = fixture.user(b, "member")
    steps.call(b, "grant", { subject_id = id, mask = 3 })
    local function set(item: string, value: string, by_writer: boolean?)
        local out = assert((by_writer and writer or b.call)("apply", { ops = { { op = "set", item = item, values = { color = value } } } }))
        test.eq(out.outcomes[1].status, "applied")
    end
    set(r[1], "moss")
    set(r[2], "moss")
    set(r[3], "slate")
    set(r[2], "slate", true)
    set(r[1], "slate")
    set(r[1], "clay", true)
    set(r[5], "slate")
    steps.apply_batches(b, { { op = "set", item = r[4], values = { size = 41 } } })
    local at = steps.call(b, "list_history", { item = { id = r[3] } }).entries[1].at :: string
    local last = steps.call(b, "list_history", { item = { id = r[5] } }).entries[1].at :: string
    local first = steps.call(b, "list_history", { item = { id = r[2] } }).entries[2].at :: string
    return t, id, at, last, first
end

local function define()
    test.describe("history conditions", function()
        test.it("includes the exact timestamp at both ends of a history window", function()
            local t, _, at = history()
            test.eq(fixtures.ids(t, was({ during = { at, at } })), "r3")
            local parsed = assert(time.parse(time.RFC3339, at))
            local whole = clock.timestamp(parsed)
            local second = whole:sub(1, 19) .. "Z"
            local later = clock.offset(1, assert(time.parse(time.RFC3339, second)))
            local id = fixtures.leaf("id", "eq", t.items[3])
            test.eq(fixtures.ids(t, { ["and"] = { id, was({ during = { second, later } }) } }), "r3")
            test.eq(fixtures.ids(t, { ["and"] = { id, was({ during = { later, later } }) } }), "")
        end)

        test.it("answers was, by and during over committed field changes", function()
            local t, writer, at, _, first = history()
            local cases: { { unknown } } = {
                { was({ was = "moss" }), "r1,r2,r5" },
                { was({ was = "clay" }), "r1" },
                { was({ was = "never" }), "" },
                { was({ by = writer }), "r1,r2" },
                { was({ field = "size", by = t.board.actor:id() }), "r4" },
                { was({}), "r1,r2,r3,r5" },
                { was({ during = { first, at } }), "r2,r3" },
                { was({ was = "slate", by = writer }), "r2" },
                { was({ was = "moss", by = writer }), "" },
                { was({ field = "size", was = 40 }), "r4" },
                { was({ field = "size", was = 41 }), "r4" },
            }
            for i, c in ipairs(cases) do test.eq(fixtures.ids(t, c[1] :: Map), c[2], "case " .. i) end
        end)

        test.it("uses the value held in the window, including before the first tracked write", function()
            local t, _, at, last, first = history()
            test.eq(fixtures.ids(t, was({ was = "moss", during = { at, at } })), "r1,r2,r5")
            test.eq(fixtures.ids(t, was({ was = "moss", during = { first, first } })), "r1,r2,r5")
            test.eq(fixtures.ids(t, was({ was = "clay", during = { at, at } })), "")
            test.eq(fixtures.ids(t, was({ was = "slate", during = { at, at } })), "r3")
            local after = clock.offset(1, assert(time.parse(time.RFC3339, last)))
            test.eq(fixtures.ids(t, was({ was = "moss", during = { after, after } })), "")
            test.eq(fixtures.ids(t, was({ was = "slate", during = { after, after } })), "r2,r3,r5")
        end)

        test.it("nests under connectives with exact complements", function()
            local t, writer = history()
            test.eq(fixtures.ids(t, { ["not"] = was({ by = writer }) }), "r3,r4,r5,r6,r7,r8")
            test.eq(fixtures.ids(t, { ["and"] = { was({ was = "moss" }), fixtures.leaf("color", "eq", "clay") } }), "r1")
            test.eq(fixtures.ids(t, { ["or"] = { was({ field = "size" }), fixtures.leaf("color", "is_null", true) } }), "r4,r7,r8")
        end)

        test.it("refuses a condition it cannot answer truthfully", function()
            local b = fixtures.table().board
            local refused: { Map } = {
                { history = {} }, { history = "moss" }, { history = { was = "moss" } },
                { history = { field = "nope" } }, { history = { field = "color", extra = 1 } },
                { history = { field = "color" }, field = "color" },
                was({ by = 3 }), was({ by = "" }), was({ was = {} }),
                was({ field = "size", was = "x" }), was({ during = "2026" }),
                was({ during = { "2026-01-01T00:00:00Z" } }),
                was({ during = { "2026-01-02T00:00:00Z", "2026-01-01T00:00:00Z" } }),
                was({ during = { "soon", "later" } }), was({ during = { "2026-01-01", "2026-01-02" } }),
                was({ field = "tags", was = "a" }), was({ field = "folded", was = "MOSS" }),
            }
            for i, where in ipairs(refused) do
                local _, err = fixtures.run(b, where)
                test.eq(assert(err, "case " .. i):kind(), errors.INVALID, "case " .. i)
            end
        end)
    end)

    test.describe("operands", function()
        test.it("resolves $actor and $now where a value is taken", function()
            local t, _, at, _, first = history()
            test.eq(fixtures.ids(t, was({ by = { ["$actor"] = "id" }, during = { first, at } })), "r2,r3")
            test.eq(fixtures.ids(t, was({ during = { at, { ["$now"] = "P0D" } } })), "r1,r2,r3,r5")
            local dates = fixtures.table()
            test.eq(fixtures.ids(dates, fixtures.leaf("at", "lt", { ["$now"] = "P36500D" })), "r1,r2,r3,r4")
            test.eq(fixtures.ids(dates, fixtures.leaf("at", "gt", { ["$now"] = "P36500D" })), "")
            test.eq(fixtures.ids(dates, fixtures.leaf("at", "lt", { ["$now"] = "-P36500D" })), "")
            test.eq(fixtures.ids(dates, fixtures.leaf("color", "neq", { ["$actor"] = "id" })), "r1,r2,r3,r4,r5,r6,r7,r8")
            test.eq(fixtures.ids(dates, fixtures.leaf("color", "in", { "moss", { ["$actor"] = "id" } })), "r1,r2")
        end)

        test.it("refuses repeated out-of-order and mixed-week duration units", function()
            local b = fixtures.table().board
            for _, offset in ipairs({ "PT1H1H", "PT1M1H", "P1W1D", "P1D1D", "PT1S1M" }) do
                local _, err = fixtures.run(b, fixtures.leaf("at", "lt", { ["$now"] = offset }))
                test.eq(assert(err, offset):details().code, "invalid_operand", offset)
            end
        end)

        test.it("reads $now offsets in weeks, days, hours, minutes and seconds", function()
            local b = fixtures.table().board
            for _, offset in ipairs({ "PT0S", "-PT1H", "-P2W", "-P1DT2H3M4S", "PT90M" }) do
                local _, err = fixtures.run(b, fixtures.leaf("at", "lt", { ["$now"] = offset }))
                test.is_nil(err, offset)
            end
        end)

        test.it("refuses unknown operands, offsets and misplaced operands", function()
            local b = fixtures.table().board
            local refused: { Map } = {
                fixtures.leaf("color", "eq", { ["$actor"] = "groups" }),
                fixtures.leaf("color", "eq", { ["$actor"] = "name" }),
                fixtures.leaf("color", "eq", { ["$thing"] = "id" }),
                fixtures.leaf("color", "eq", { ["$actor"] = "id", extra = 1 }),
                fixtures.leaf("at", "lt", { ["$now"] = "soon" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P" }),
                fixtures.leaf("at", "lt", { ["$now"] = "PT" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P1M" }),
                fixtures.leaf("at", "lt", { ["$now"] = "P1Y" }),
                fixtures.leaf("at", "lt", { ["$now"] = 5 }),
                fixtures.leaf("at", "lt", { ["$now"] = "P99999999999999D" }),
                fixtures.leaf("size", "lt", { ["$now"] = "P0D" }),
                fixtures.leaf("size", "eq", { ["$actor"] = "id" }),
                was({ by = { ["$now"] = "P0D" } }),
                was({ during = { { ["$actor"] = "id" }, "2026-01-01T00:00:00Z" } }),
            }
            for i, where in ipairs(refused) do
                local _, err = fixtures.run(b, where)
                test.not_nil(err, "case " .. i)
            end
            local node, err = filter.compile(fixtures.leaf("color", "eq", { ["$actor"] = "id" }),
                { reader = { board_id = b.id, allows = fixtures.READER.allows }, resolve = fixtures.resolve, relations = {} })
            test.is_nil(node)
            test.not_nil(err)
        end)
    end)

    test.describe("time keys", function()
        test.it("orders fractional seconds with whole seconds", function()
            local t = fixtures.table()
            local plain = "2026-01-01T00:00:00Z"
            steps.apply_batches(t.board, { { op = "set", item = t.items[5], values = { at = "2026-01-01T00:00:00.5Z" } } })
            test.eq(fixtures.ids(t, fixtures.leaf("at", "gt", plain)), "r2,r3,r4,r5")
            test.eq(fixtures.ids(t, fixtures.leaf("at", "eq", "2026-01-01T00:00:00.500Z")), "r5")
            test.eq(fixtures.ids(t, fixtures.leaf("at", "lt", "2026-01-01T00:00:00.9Z")), "r1,r5")
            test.eq(fixtures.ids(t, fixtures.leaf("at", "eq", "2026-01-01T00:00:00.0Z")), "r1")
        end)
    end)
end

return { run = test.run_cases(define) }
