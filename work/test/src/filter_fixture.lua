-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Committed boards and labels for filter and query cases.
local sql = require("sql")
local generated = require("generated")
local query_sql = require("query_sql")
local clock = require("clock")
local time = require("time")
local filter = require("filter")
local storage = require("storage")
local fixture = require("fixture")
local steps = require("steps")
local layout = require("layout")
local types = require("types")

type Map = { [string]: unknown }
type Query = { where: types.Where?, count: integer?, sorts: { types.Sort }?, after: types.Cursor? }

local M = {}

M.Query = Query
M.ALL = 8

local FIELDS: { [string]: types.ColumnTarget } = {
    color = { column = "f1", kind = "key", set = false, field_id = 1, shape = { form = "text", cardinality = "one", config = {} } },
    size = { column = "f2", kind = "number", set = false, field_id = 2, shape = { form = "int", cardinality = "one", config = {} } },
    at = { column = "f5", kind = "key", set = false, field_id = 5, shape = { form = "time", cardinality = "one", config = {} } },
    folded = { column = "f1", kind = "key", set = false, field_id = 1, shape = { form = "text", cardinality = "one", config = { case = "insensitive" } } },
    shade = { column = "f6", kind = "key", set = false, shape = { form = "text", cardinality = "one", config = { case = "insensitive" } } },
    tags = { column = "f3", kind = "key", set = true, field_id = 3, shape = { form = "text", cardinality = "one", config = {} } },
}

local function resolve(code: string, _ctx: { [string]: string }?): (types.ColumnTarget?, error?)
    local t = FIELDS[code]
    if not t then return nil, errors.new({ kind = errors.INVALID, message = "unknown field " .. code }) end
    return t, nil
end
M.resolve = resolve

local allows = function(wanted: string): boolean return wanted == "read" end
M.READER = { board_id = "gold-board", actor = "u1", allows = allows }

type Fixture = { board: fixture.Handle, table: types.GeneratedTable, items: { string },
    labels: { [string]: string }, reader: types.Reader, resolve: types.Resolver }
M.Fixture = Fixture

-- ROWS holds a value, a different value and no value for each column:
-- r1..r3 are moss, r4..r6 slate, r7 and r8 empty.
local ROWS: { Map } = {
    { color = "moss", size = 10, at = "2026-01-01T00:00:00Z", tags = { "a", "b" } },
    { color = "moss", size = 20, at = "2026-02-01T00:00:00Z", tags = { "a" } },
    { color = "moss-green", size = 30, at = "2026-03-01T00:00:00Z", tags = { "c" } },
    { color = "slate", size = 40, at = "2026-04-01T00:00:00Z", tags = { "c" } },
    { color = "slate", size = 50, tags = { "d" } },
    { color = "dark 100% _slate", size = 60, tags = {} },
    { tags = { "a" } },
    { tags = {} },
}

function M.declaration(): Map
    local d = fixture.declaration(fixture.fresh_prefix())
    d.fields = {
        { code = "color", form = "text", index = "key", track = true },
        { code = "size", form = "int", index = "number", track = true },
        { code = "tags", form = "text", cardinality = "set", index = "key" },
        { code = "folded", form = "text", index = "key", config = { case = "insensitive" } },
        { code = "at", form = "time", index = "key" },
    }
    d.item_types = { { id = "task", process = "delivery", parent_types = { false, "task" },
        fields = { "color", "size", "tags", "folded", "at" } } }
    return d
end

function M.seed(board: fixture.Handle, rows: { Map }, prefix: string?): Fixture
    local ops: { Map } = {}
    for i, values in ipairs(rows) do ops[i] = { op = "create", type = "task", values = values } end
    local items: { string } = {}
    local labels: { [string]: string } = {}
    for i, outcome in ipairs(steps.apply_batches(board, ops)) do
        local id = outcome.item :: string
        items[i] = id
        labels[id] = string.format(prefix or "r%d", i)
    end
    local schema = steps.call(board, "get_schema", {})
    local compiled = schema.compiled :: types.Compiled
    local fields: { [string]: types.Field } = {}
    for _, field in ipairs(compiled.fields) do fields[field.code] = field end
    local generated_table = generated.spec(board.id, layout.layout(compiled))
    local function column(code: string, ctx: { [string]: string }?): (types.ColumnTarget?, error?)
        local target, err = resolve(code, ctx)
        if not target then return nil, err end
        local field = fields[code]
        local name = "f" .. field.id .. "_" .. (target.set and "set" or target.kind)
        return { column = name, kind = target.kind, set = target.set, field_id = field.id, shape = target.shape }, nil
    end
    return { board = board, table = generated_table, items = items, labels = labels,
        reader = { board_id = board.id, actor = board.actor:id(), allows = allows }, resolve = column }
end

function M.table(rows: { Map }?, board: fixture.Handle?): Fixture
    return M.seed(board or fixture.board({ declaration = M.declaration() }), rows or ROWS)
end

function M.plan(reader: types.Reader, t: types.GeneratedTable, dialect: string, q: Query, resolve: types.Resolver,
    conditions: { types.Condition }, checked: { types.Condition }, limit: integer, now: time.Time?): (storage.Plan?, error?)
    local filters: { types.Condition } = {}
    if q.where then
        local env: types.OperandEnv = { actor = reader.actor, now = function(seconds: integer): string return clock.offset(seconds, now or time.now()) end }
        local node, err = filter.compile(q.where, { reader = reader, operands = env, relations = t.relations, resolve = resolve })
        if err or not node then return nil, err end
        local condition, cerr = query_sql.render(node, { names = t.names, dialect = dialect, board_id = reader.board_id })
        if cerr or not condition then return nil, cerr end
        filters[1] = condition
    end
    for _, condition in ipairs(checked) do filters[#filters + 1] = condition end
    return query_sql.plan(t, dialect, reader.board_id, { count = q.count, sorts = q.sorts, after = q.after }, resolve,
        conditions, filters, limit)
end

function M.ids(t: Fixture, where: Map): string
    local result, err = M.run(t.board, where)
    assert(result, steps.detail(err))
    local out: { string } = {}
    for i, item in ipairs(result.items) do out[i] = assert(t.labels[item.id]) end
    table.sort(out)
    return table.concat(out, ",")
end

function M.run(board: fixture.Handle, where: Map): (Map?, error?)
    local out, err = board.call("query", { where = where, limit = 50, include_trashed = true })
    return out :: Map?, err
end

function M.leaf(field: string, op: string, value: unknown): Map
    return { field = field, op = op, value = value }
end

function M.db(): sql.DB
    local h, err = sql.get("app:db")
    assert(h, tostring(err))
    return h
end


return M
