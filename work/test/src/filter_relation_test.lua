-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Relation conditions: some, every and none over the items a typed link reaches.
local test = require("test")
local fixtures = require("filter_fixture")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")

type Map = { [string]: unknown }

local function related(): fixtures.Fixture
    local admin = scoped.admin()
    local declaration = fixtures.declaration()
    declaration.relation_types = {
        { id = "blocks", outward = "blocks", inward = "blocked_by" },
        { id = "related", outward = "related", symmetric = true },
        { id = "depends", outward = "depends_on", inward = "needed_by" },
    }
    local t = fixtures.table(nil, scoped.board(admin, declaration))
    local other = scoped.board(admin, fixtures.declaration())
    local remote = steps.create(other, "task")
    local r = t.items
    steps.apply_batches(t.board, {
        { op = "link", item = r[1], type = "blocks", target = { item = r[2] } },
        { op = "link", item = r[1], type = "blocks", target = { item = r[3] } },
        { op = "link", item = r[4], type = "blocks", target = { item = r[5] } },
        { op = "link", item = r[5], type = "blocks", target = { item = r[1] } },
        { op = "link", item = r[6], type = "blocks", target = { board = other.id, item = remote } },
        { op = "link", item = r[2], type = "related", target = { item = r[4] } },
        { op = "link", item = r[3], type = "depends", target = { item = r[8] } },
        { op = "delete", item = r[8] },
    })
    steps.apply_batches(other, {
        { op = "link", item = remote, type = "blocks", target = { board = t.board.id, item = r[7] } },
    })
    return t
end

local function rel(name: string, q: string, where: Map?, dir: string?): Map
    return { rel = name, q = q, where = where, dir = dir }
end

local MOSS = fixtures.leaf("color", "eq", "moss")
local SLATE = fixtures.leaf("color", "eq", "slate")
local MOSSY = fixtures.leaf("color", "starts_with", "moss")

local function define()
    test.describe("quantifiers", function()
        test.it("answers some, every and none in each direction", function()
            local t = related()
            local cases: { { unknown } } = {
                { rel("blocks", "some", MOSS), "r1,r5" },
                { rel("blocks", "some"), "r1,r4,r5" },
                { rel("blocks", "every", MOSSY), "r1,r2,r3,r5,r7,r8" },
                { rel("blocks", "none", MOSS), "r2,r3,r4,r7,r8" },
                { rel("blocks", "none"), "r2,r3,r7,r8" },
                { rel("blocks", "some", MOSS, "inward"), "r2,r3" },
                { rel("blocks", "every", SLATE, "inward"), "r1,r4,r5,r6,r8" },
                { rel("blocks", "none", MOSS, "inward"), "r1,r4,r5,r6,r8" },
                { rel("related", "some", SLATE), "r2" },
                { rel("related", "some", MOSS), "r4" },
                { rel("related", "none", MOSS), "r1,r2,r3,r5,r6,r7,r8" },
                { rel("blocks", "some", fixtures.leaf("tags", "has", "c")), "r1" },
                { rel("blocks", "some", fixtures.leaf("size", "gt", 45)), "r4" },
                { rel("blocks", "some", fixtures.leaf("size", "gt", 55)), "" },
            }
            for i, c in ipairs(cases) do test.eq(fixtures.ids(t, c[1] :: Map), c[2], "case " .. i) end
        end)

        test.it("ignores links to trashed items, and matches again after restore", function()
            local t = related()
            test.eq(fixtures.ids(t, rel("depends", "some")), "")
            test.eq(fixtures.ids(t, rel("depends", "none")), "r1,r2,r3,r4,r5,r6,r7,r8")
            test.eq(fixtures.ids(t, rel("depends", "every", MOSS)), "r1,r2,r3,r4,r5,r6,r7,r8")
            steps.apply_batches(t.board, { { op = "delete", item = t.items[2] } })
            test.eq(fixtures.ids(t, rel("blocks", "some", MOSS)), "r5")
            steps.apply_batches(t.board, { { op = "restore", item = t.items[2] } })
            test.eq(fixtures.ids(t, rel("blocks", "some", MOSS)), "r1,r5")
        end)

        test.it("answers every and none false over a link it cannot read", function()
            local t = related()
            local outward = fixtures.ids(t, rel("blocks", "every", MOSSY))
            test.is_true(outward:find("r6", 1, true) == nil)
            test.is_true(fixtures.ids(t, rel("blocks", "none")):find("r6", 1, true) == nil)
            test.is_true(fixtures.ids(t, rel("blocks", "every", SLATE, "inward")):find("r7", 1, true) == nil)
            test.is_true(fixtures.ids(t, rel("blocks", "some")):find("r6", 1, true) == nil)
        end)

        test.it("nests under connectives and other relations, each over its own row", function()
            local t = related()
            test.eq(fixtures.ids(t, rel("blocks", "some", rel("blocks", "some", MOSS))), "r4,r5")
            test.eq(fixtures.ids(t, { ["not"] = rel("blocks", "some", MOSS) }), "r2,r3,r4,r6,r7,r8")
            test.eq(fixtures.ids(t, { ["and"] = { rel("blocks", "some", MOSS), SLATE } }), "r5")
            test.eq(fixtures.ids(t, rel("blocks", "some", { ["not"] = MOSS })), "r1,r4")
            test.eq(fixtures.ids(t, rel("blocks", "some", { ["and"] = { MOSSY, rel("related", "some", SLATE) } })), "r1")
        end)

        test.it("asks history about the row the relation reaches", function()
            local t = related()
            local writer, id = fixture.user(t.board, "member")
            steps.call(t.board, "grant", { subject_id = id, mask = 3 })
            local result = assert(writer("apply", { ops = { { op = "set", item = t.items[2], values = { color = "changed" } } } }))
            test.eq(result.outcomes[1].status, "applied")
            local by_writer = { history = { field = "color", by = id } }
            test.eq(fixtures.ids(t, rel("blocks", "some", by_writer)), "r1")
            test.eq(fixtures.ids(t, by_writer), "r2")
        end)

        test.it("refuses what it cannot answer and crosses a bounded number of relations", function()
            local t = related()
            local refused: { Map } = {
                rel("nope", "some"),
                rel("blocks", "most"),
                rel("blocks", "every"),
                rel("blocks", "some", nil, "sideways"),
                rel("related", "some", nil, "inward"),
                { rel = 1, q = "some" },
                { rel = "blocks" },
                { rel = "blocks", q = "some", extra = 1 },
                rel("blocks", "some", {}),
                rel("blocks", "some", fixtures.leaf("nope", "eq", 1)),
                rel("blocks", "some", rel("blocks", "some", rel("blocks", "some", rel("blocks", "some")))),
            }
            for i, where in ipairs(refused) do
                local _, err = fixtures.run(t.board, where)
                test.not_nil(err, "case " .. i)
                test.eq((err :: error):kind(), errors.INVALID, "case " .. i)
            end
            local _, depth = fixtures.run(t.board, rel("blocks", "some", rel("blocks", "some", rel("blocks", "some"))))
            test.eq(depth:details().code, "relation_depth")
            local plain = fixtures.table()
            local _, none = fixtures.run(plain.board, rel("related", "some"))
            test.not_nil(none)
        end)
    end)
end

return { run = test.run_cases(define) }
