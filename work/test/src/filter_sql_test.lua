-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("filter_fixture")
local filter = require("filter")
local seams = require("seams")
local search = require("search")
local query_sql = require("query_sql")
local types = require("types")
local json = require("json")
local golden = require("golden")

local hooks: types.PredicateHooks = { operand = seams.operand, search = search.predicate }
local leaf = fixture.leaf
local from, to = "2026-01-01T00:00:00Z", "2026-02-01T00:00:00Z"
local ids_scope, text_scope = "app:model_search_ids", "app:model_search"

local cases: { { name: string, where: unknown } } = {
    { name = "id", where = leaf("id", "in", { "r1", "r2" }) },
    { name = "eq", where = leaf("color", "eq", { ["$actor"] = "id" }) },
    { name = "neq", where = leaf("color", "neq", "slate") },
    { name = "in", where = leaf("color", "in", { "moss", "slate" }) },
    { name = "nin", where = leaf("size", "nin", { 1, 2 }) },
    { name = "null", where = leaf("color", "is_null", true) },
    { name = "present", where = leaf("color", "is_null", false) },
    { name = "lt", where = leaf("size", "lt", 1) },
    { name = "lte", where = leaf("size", "lte", 2) },
    { name = "gt", where = leaf("size", "gt", 3) },
    { name = "gte", where = leaf("size", "gte", 4) },
    { name = "between", where = leaf("size", "between", { 1, 2 }) },
    { name = "prefix", where = leaf("folded", "starts_with", "MOSS") },
    { name = "terminal_prefix", where = leaf("color", "starts_with", utf8.char(0x10FFFF)) },
    { name = "contains", where = leaf("color", "contains", "m_os%") },
    { name = "state", where = leaf("color", "is_state", "cleared") },
    { name = "set_has", where = leaf("tags", "has", "moss") },
    { name = "set_in", where = leaf("tags", "in", { "red", "blue" }) },
    { name = "set_nin", where = leaf("tags", "nin", { "red", "blue" }) },
    { name = "set_null", where = leaf("tags", "is_null", true) },
    { name = "set_present", where = leaf("tags", "is_null", false) },
    { name = "member", where = leaf("owner", "member_of", "team") },
    { name = "member_set", where = leaf("owners", "member_of", { "team" }) },
    { name = "member_empty", where = leaf("owners", "member_of", "nobody") },
    { name = "logic", where = { ["and"] = { leaf("size", "gt", 1),
        { ["or"] = { leaf("tags", "has", "red"), { ["not"] = leaf("color", "eq", "slate") } } } } } },
    { name = "history_change", where = { history = { field = "color", changed = true, from = "moss", to = "slate", by = "u2", during = { from, to } } } },
    { name = "history_held", where = { history = { field = "color", was = "moss" } } },
    { name = "history_held_by", where = { history = { field = "color", was = "moss", by = { ["$actor"] = "id" } } } },
    { name = "history_overlap", where = { history = { field = "color", was = "moss", during = { from, to } } } },
    { name = "history_overlap_by", where = { history = { field = "color", was = "moss", by = "u2", during = { from, to } } } },
    { name = "interval_held", where = { history = { field = "state", was = "open", by = "u2", during = { from, to } } } },
    { name = "interval_change", where = { history = { field = "state", changed = true, from = "open", to = "closed", by = "u2", during = { from, to } } } },
    { name = "children", where = { children = true, q = "every", where = leaf("color", "eq", "moss") } },
    { name = "outward", where = { rel = "depends", q = "some" } },
    { name = "inward", where = { rel = "depends", dir = "inward", q = "none" } },
    { name = "symmetric", where = { rel = "relates", q = "every", where = { children = true, q = "some" } } },
    { name = "awaiting", where = { children = true, q = "some", where = { awaiting = true } } },
    { name = "match", where = { match = "MOSS" } },
    { name = "match_empty", where = { match = "empty" } },
    { name = "match_incomplete", where = { ["or"] = { { match = "partial" }, leaf("tags", "is_null", false) } } },
    { name = "not_incomplete", where = { ["not"] = { match = "partial" } } },
    { name = "some_incomplete", where = { rel = "depends", q = "some", where = { match = "partial" } } },
    { name = "none_incomplete", where = { rel = "depends", q = "none", where = { match = "partial" } } },
}

local function resolve(field: string, ctx: { [string]: string }?): (types.ColumnTarget?, error?)
    if field == "id" or field == "state" or field == "owner" or field == "owners" then
        return { column = field == "id" and "item_id" or field, kind = "key", set = field == "owners",
            shape = { form = "text", cardinality = "one", config = {} }, intervals = field == "state",
            field_id = field == "state" and -1 or nil, principal = field == "owner" or field == "owners",
            memberships = { z = { team = true }, a = { team = true }, b = { other = true } } }, nil
    end
    local target, err = fixture.resolve(field, ctx)
    if target and field == "color" then
        return { column = target.column, kind = target.kind, set = target.set, shape = target.shape,
            field_id = target.field_id, state_column = "f1_state" }, nil
    end
    return target, err
end

local function peer_visibility(alias: string): (types.Condition?, error?)
    return { sql = alias .. ".visible = ?", args = { "member" } }, nil
end

local function awaiting(alias: string): (types.Condition?, error?)
    return { sql = alias .. ".item_id = ?", args = { "actionable" } }, nil
end

local reader: types.Reader = { board_id = "gold-board", actor = "u1", allows = fixture.READER.allows,
    awaiting = awaiting, search = { ids_scope, text_scope }, plugins = { { use = "app:model_plugin" } },
    search_ids = { scopes = { [ids_scope] = {
        MOSS = { ids = { "r1", "r2" } }, empty = { ids = {} }, partial = { ids = { "r1" }, incomplete = true },
    } } :: { [string]: { [string]: types.SearchMatch } } } }
local relations: { [string]: types.Relation } = {
    depends = { id = "depends", outward = "depends on", inward = "dependency of", cardinality = "many", symmetric = false },
    relates = { id = "relates", outward = "relates to", inward = "relates to", cardinality = "many", symmetric = true },
}

local function assert_tree(value: unknown)
    if type(value) ~= "table" then return end
    local node = value :: { [unknown]: unknown }
    test.is_nil(node.sql)
    test.is_nil(node.args)
    for _, child in pairs(node) do assert_tree(child) end
end

local function define()
    test.describe("filter SQL goldens", function()
        local h = fixture.db()
        local dialect = h:type()
        h:release()
        test.it("compiles a structured tree without SQL or binds", function()
            local predicate, err = filter.compile({ ["and"] = { leaf("color", "eq", "moss"), { ["not"] = leaf("size", "gt", 1) } } },
                { reader = reader, resolve = resolve, relations = relations }, hooks)
            assert(predicate, tostring(err))
            assert_tree(predicate)
            test.eq(predicate.kind, "and")
        end)
        for _, case in ipairs(cases) do
            test.it(case.name, function()
                assert(query_sql.render, "query_sql.render is missing")
                local predicate, err = filter.compile(case.where, { reader = reader, resolve = resolve, relations = relations }, hooks)
                assert(predicate, tostring(err))
                assert_tree(predicate)
                local result, render_err = query_sql.render(predicate, { names = { base = "gold", item = "gold_items", set = "gold_set" },
                    alias = "root", dialect = dialect, board_id = reader.board_id, visibility = peer_visibility, awaiting = awaiting })
                assert(result, tostring(render_err))
                local expected = (dialect == "postgres" and golden.postgres[case.name]) or golden.sqlite[case.name]
                test.eq(result.sql, expected.sql)
                test.eq(assert(json.encode(result.args)), expected.args)
                test.eq(result.residual, expected.residual)
                test.eq(result.incomplete, expected.incomplete)
            end)
        end
    end)
end

return { run = test.run_cases(define) }
