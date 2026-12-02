-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Query compilation against committed board projections on both engines.
local test = require("test")
local sql = require("sql")
local generated = require("generated")
local query_sql = require("query_sql")
local fixtures = require("filter_fixture")
local types = require("types")
local fixture = require("fixture")
local steps = require("steps")

type Map = { [string]: unknown }

local OWNER = "00000000-0000-0000-0000-00000000000d"

local LAYOUT: types.Layout = {
    columns = {
        { field_id = 1, kind = "key", column = "f1" },
        { field_id = 2, kind = "number", column = "f2" },
    },
    sets = { { field_id = 3, kind = "key", column = "f3" } },
}

local db = fixtures.db

local function setup(): fixtures.Fixture
    local rows: { Map } = {}
    local d = fixtures.declaration()
    d.fields[#d.fields + 1] = { code = "shade", form = "text", index = "key", config = { case = "insensitive" } }
    d.item_types[1].fields[#d.item_types[1].fields + 1] = "shade"
    for i = 1, 10 do
        local color = i % 2 == 0 and "moss" or "slate"
        rows[i] = { color = color, shade = color, size = i <= 8 and 100 - i * 10 or nil,
            tags = i <= 3 and { "a", "b" } or { "c" } }
    end
    local t = fixtures.seed(fixture.board({ declaration = d }), rows, "r%02d")
    steps.apply_batches(t.board, { { op = "delete", item = t.items[10] } })
    return t
end

local function run(h: sql.DB, t: fixtures.Fixture, q: fixtures.Query, opts: Map?): ({ string }?, types.Cursor?, error?)
    local o: Map = opts or {}
    local plan, err = fixtures.plan(t.reader, t.table, h:type(), q, t.resolve,
        (o.conditions :: { types.Condition }?) or {}, (o.limit :: integer?) or 50)
    if err or not plan then return nil, nil, err end
    local page, err = query_sql.rows(h, plan)
    local rows = assert(page, tostring(err)).rows
    local limit: integer = (o.limit :: integer?) or 50
    local out: { string } = {}
    for i = 1, math.min(#rows, limit) do out[i] = assert(t.labels[tostring(rows[i].item_id)]) end
    local after = #rows > limit and query_sql.cursor_of(rows[limit], #(q.sorts or {})) or nil
    return out, after, nil
end

local function ids(h: sql.DB, t: fixtures.Fixture, q: fixtures.Query, opts: Map?): { string }
    local out, _, err = run(h, t, q, opts)
    assert(out, tostring(err))
    return out
end

local function drain(h: sql.DB, t: fixtures.Fixture, q: fixtures.Query, limit: integer): { string }
    local out: { string } = {}
    local after: types.Cursor? = nil
    for _ = 1, 30 do
        local page_q: fixtures.Query = { where = q.where, sorts = q.sorts, after = after }
        local page, next_after, err = run(h, t, page_q, { limit = limit })
        assert(page, tostring(err))
        for _, id in ipairs(page) do out[#out + 1] = id end
        after = next_after
        if not after then return out end
    end
    error("paging did not end")
end

local function define()
    test.describe("checked generated layout", function()
        test.it("builds the persisted table descriptor from the layout", function()
            test.eq(type(generated.spec), "function")
            local descriptor = generated.spec(OWNER, LAYOUT)
            test.eq(descriptor.names.item, "kickside_work_7e223cc98f7a5065_item")
            test.eq(descriptor.names.set, "kickside_work_7e223cc98f7a5065_set")
            test.eq(descriptor.layout, LAYOUT)
            test.eq(table.concat(descriptor.indexes[1], ","), "life,rank,item_id")
            test.eq(table.concat(descriptor.indexes[7], ","), "life,state,item_id")
            test.eq(descriptor.system[1].name, "type")
            test.eq(descriptor.system[1].kind, "text")
        end)

        test.it("returns malformed identifiers through the result protocol before SQL", function()
            local fake: unknown = { execute = function(_self: unknown, _statement: string, _args: unknown): (unknown, error?)
                error("invalid layout reaches SQL")
            end }
            local layout: types.Layout = { columns = { { field_id = 1, kind = "key", column = "not-a-column" } }, sets = {} }
            local err = generated.create(fake :: sql.DB, sql.type.SQLITE, generated.spec(OWNER, layout))
            test.not_nil(err)
            test.eq(err:kind(), errors.INTERNAL)
            test.eq(err:details().code, "internal")
        end)
    end)

    test.describe("generated tables and queries", function()
        test.it("filters key, number and set columns and refuses bad requests", function()
            local h = db()
            local t = setup()
            test.eq(#ids(h, t, { where = { field = "color", op = "eq", value = "moss" } }), 5)
            test.eq(#ids(h, t, { where = { field = "size", op = "gte", value = 50 } }), 5)
            test.eq(#ids(h, t, { where = { field = "size", op = "in", value = { 90, 20 } } }), 2)
            test.eq(#ids(h, t, { where = { field = "tags", op = "in", value = { "b", "z" } } }), 3)
            test.eq(#ids(h, t, { where = { field = "shade", op = "eq", value = "MOSS" } }), 5)
            test.eq(#ids(h, t, { where = { ["and"] = { { field = "color", op = "eq", value = "moss" }, { field = "size", op = "lt", value = 50 } } } }), 2)
            for _, bad in ipairs({
                { where = { field = "nope", op = "eq", value = 1 } },
                { where = { field = "size", op = "ne", value = 1 } },
                { where = { field = "size", op = "eq", value = "x" } },
                { where = { field = "size", op = "in", value = {} } },
                { where = { field = "tags", op = "lt", value = "a" } },
                { sorts = { { field = "tags" } } },
            } :: { fixtures.Query }) do
                local _, _, err = run(h, t, bad)
                test.not_nil(err)
            end
            h:release()
        end)

        test.it("applies conditions over both aliases", function()
            local h = db()
            local t = setup()
            test.eq(#ids(h, t, {}, { conditions = { { sql = "i.life = ?", args = { "trashed" } } } }), 1)
            test.eq(#ids(h, t, {}, { conditions = { { sql = "i.life = ?", args = { "live" } }, { sql = "r.number <> ?", args = { 3 }, item_row = true } } }), 8)
            h:release()
        end)

        test.it("sorts nulls last in both directions and pages without overlap", function()
            local h = db()
            local t = setup()
            local up = drain(h, t, { sorts = { { field = "size" } } }, 3)
            test.eq(#up, 10)
            test.eq(up[1], "r08")
            test.eq(up[8], "r01")
            local down = drain(h, t, { sorts = { { field = "size", dir = "desc" } } }, 3)
            test.eq(down[1], "r01")
            test.eq(down[8], "r08")
            local first_null = t.items[9] < t.items[10] and "r09" or "r10"
            local second_null = t.items[9] < t.items[10] and "r10" or "r09"
            test.eq(down[9], first_null)
            test.eq(down[10], second_null)
            local plain = drain(h, t, {}, 4)
            test.eq(#plain, 10)
            local item_ids = { table.unpack(t.items) }
            table.sort(item_ids)
            test.eq(plain[1], t.labels[item_ids[1]])
            local ties = drain(h, t, { sorts = { { field = "color" } } }, 2)
            local seen: { [string]: boolean } = {}
            for _, id in ipairs(ties) do
                test.is_nil(seen[id])
                seen[id] = true
            end
            test.eq(#ties, 10)
            h:release()
        end)

        test.it("keeps existing indexed values while adding another indexed field", function()
            local t = setup()
            local committed = steps.call(t.board, "apply_schema", {
                declaration = { fields = { { code = "score", form = "int", index = "number" } } },
            })
            test.eq(committed.generation, 2)
            local h = db()
            test.eq(#ids(h, t, { where = { field = "color", op = "eq", value = "moss" } }), 5)
            h:release()
        end)
    end)
    test.describe("generated table edges", function()
        test.it("derives stable names per board", function()
            test.is_false(generated.names("o1").item == generated.names("o2").item)
        end)

        test.it("replaces an item's rows on rewrite", function()
            local h = db()
            local t = setup()
            steps.apply_batches(t.board, { { op = "set", item = t.items[1], values = { color = "clay", tags = { "z" } } } })
            test.eq(#ids(h, t, { where = { field = "color", op = "eq", value = "clay" } }), 1)
            test.eq(#ids(h, t, { where = { field = "tags", op = "has", value = "a" } }), 2)
            test.eq(#ids(h, t, { where = { field = "tags", op = "has", value = "z" } }), 1)
            h:release()
        end)

        test.it("rebuilds the changed column and keeps the column whose kind stays", function()
            local h = db()
            local dialect = h:type()
            h:release()
            local statements: { string } = {}
            local recorder = { execute = function(_, statement: string)
                statements[#statements + 1] = statement
                return nil, nil
            end }
            local next_layout: types.Layout = {
                columns = { { field_id = 1, kind = "number", column = "f1" }, LAYOUT.columns[2] },
                sets = LAYOUT.sets,
            }
            local t = generated.spec(OWNER, next_layout)
            assert(not generated.alter((recorder :: unknown) :: sql.DB, dialect, t, LAYOUT))
            local ddl = table.concat(statements, "\n")
            local number = dialect == sql.type.POSTGRES and "bigint" or "INTEGER"
            test.eq(#statements, 5)
            test.is_true(ddl:find("DROP COLUMN f1", 1, true) ~= nil, ddl)
            test.is_true(ddl:find("ADD COLUMN f1 " .. number, 1, true) ~= nil, ddl)
            test.is_true(ddl:find("f2", 1, true) == nil, ddl)
        end)

        test.it("refuses a generated row without a system value before inserting it", function()
            local statements: { string } = {}
            local fake = { execute = function(_, statement: string)
                statements[#statements + 1] = statement
                return nil, nil
            end }
            local t = generated.spec(OWNER, LAYOUT)
            local err = generated.write_rows((fake :: unknown) :: sql.DB, t,
                { { id = "x", system = { life = "live" }, values = {}, sets = {} } }, 100)
            test.eq(assert(err):details().code, "row_corrupt")
            test.eq(#statements, 1)
            test.is_true(statements[1]:find("DELETE", 1, true) == 1)
        end)
    end)

    test.describe("compiler edges", function()
        test.it("binds hostile values everywhere", function()
            local h = db()
            local t = setup()
            local hostile = "x' OR '1'='1"
            test.eq(#ids(h, t, { where = { field = "color", op = "eq", value = hostile } }), 0)
            test.eq(#ids(h, t, { where = { field = "tags", op = "in", value = { hostile } } }), 0)
            local plan = assert(fixtures.plan(t.reader, t.table, h:type(), { after = { id = hostile } }, t.resolve, {}, 10))
            local statement, args = query_sql.statement(plan, h:type())
            test.is_true(statement:find(hostile, 1, true) == nil)
            local bound = false
            for _, value in ipairs(args) do if value == hostile then bound = true end end
            test.is_true(bound)
            test.eq(#ids(h, t, {}, { conditions = { { sql = "i.life = ?", args = { hostile } } } }), 0)
            test.eq(#ids(h, t, {}), 10)
            h:release()
        end)

        test.it("pages a text sort with a text cursor", function()
            local h = db()
            local t = setup()
            local first, after = run(h, t, { sorts = { { field = "color" } } }, { limit = 3 })
            test.eq(#(first :: { string }), 3)
            test.eq((after :: types.Cursor).v, "moss")
            local second = assert((run(h, t, { sorts = { { field = "color" } }, after = after }, { limit = 20 })))
            test.eq(#second, 7)
            h:release()
        end)

        test.it("walks nulls from a null cursor", function()
            local h = db()
            local t = setup()
            local first, second = t.items[9], t.items[10]
            if second < first then first, second = second, first end
            local out = assert((run(h, t, { sorts = { { field = "size" } }, after = { id = first } })))
            test.eq(#out, 1)
            test.eq(out[1], t.labels[second])
            h:release()
        end)

        test.it("leaves other boards' items out of the join", function()
            local h = db()
            local t = setup()
            local other = setup()
            t.reader.board_id = other.board.id
            local out = assert((run(h, t, {})))
            test.eq(#out, 0)
            t.reader.board_id = t.board.id
            test.eq(#assert((run(h, t, {}))), 10)
            h:release()
        end)

    end)
end

return { run = test.run_cases(define) }
