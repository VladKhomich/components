-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local approvals = require("approvals")
local codec = require("codec")
local declaration = require("declaration")
local document = require("document")
local formula = require("formula")
local item_repo = require("item_repo")
local predicates = require("predicates")
local rules = require("rules")
local schema_repo = require("schema_repo")
local storage = require("storage")
local tables = require("tables")
local types = require("types")
local values = require("values")

local M = {}

local function unavailable(message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = false, message = message, details = { code = "contract_unavailable" } })
end

-- The host visibility clause has its own bound across the root and graph peers.
function M.visibility(board: types.Board, dialect: string): types.VisibilityCondition
    local tree = rules.visibility_tree(board)
    local actor = board.caller and board.caller.principal.id
    local remaining = 4096
    local function compile(raw: unknown, alias: string): (types.Condition?, error?)
        local node = raw :: { [string]: unknown }
        local connective = node["or"] and "or" or node["and"] and "and" or nil
        if not connective then
            local leaf, err = predicates.compile(board.compiled, board.board_id, actor, raw, dialect, nil, { alias = alias })
            if err or not leaf then return nil, unavailable("visibility cannot compile") end
            remaining = remaining - #leaf.args
            if remaining < 0 then return nil, unavailable("visibility exceeds its bound of 4096 parameters") end
            return leaf, nil
        end
        local parts: { string } = {}
        local args: { unknown } = {}
        for _, child in ipairs(node[connective] :: { unknown }) do
            local fragment, err = compile(child, alias)
            if err or not fragment then return nil, err end
            parts[#parts + 1] = "(" .. fragment.sql .. ")"
            for _, value in ipairs(fragment.args) do args[#args + 1] = value end
        end
        return { sql = "(" .. table.concat(parts, connective == "or" and " OR " or " AND ") .. ")", args = args }, nil
    end
    return function(alias: string): (types.Condition?, error?)
        if tree == nil then return { sql = "1 = 1", args = {} }, nil end
        return compile(tree, alias)
    end
end

function M.condition(board: types.Board, dialect: string): (types.Condition?, error?)
    return M.visibility(board, dialect)("i")
end

function M.holders_condition(board: types.Board, list: { types.Holder }, alias: string, fields: { [string]: types.Field }): (types.Condition?, error?)
    local caller = board.caller
    if not caller then return nil, errors.new({ kind = errors.INTERNAL, message = "caller authority is unresolved", details = { code = "caller_unresolved" } }) end
    local args: { unknown } = {}
    local postgres = board.dialect == "postgres"
    local principals: { string } = { caller.principal.kind .. ":" .. caller.principal.id }
    for group in pairs(caller.groups) do principals[#principals + 1] = "group:" .. group end
    local function held(field: types.Field): string
        local prefix: string
        if field.cardinality == "one" then
            if postgres then
                args[#args + 1] = tostring(field.id)
                args[#args + 1] = tostring(field.id)
                prefix = "((" .. alias .. ".document::jsonb -> ? -> 'p' -> 'ref' ->> 0) = 'principal' AND (" .. alias .. ".document::jsonb -> ? -> 'p' -> 'ref' ->> 1) IN ("
            else
                args[#args + 1] = "$." .. field.id .. ".p.ref[0]"
                args[#args + 1] = "$." .. field.id .. ".p.ref[1]"
                prefix = "(json_extract(" .. alias .. ".document, ?) = 'principal' AND json_extract(" .. alias .. ".document, ?) IN ("
            end
        else
            args[#args + 1] = postgres and tostring(field.id) or ("$." .. field.id .. ".p")
            prefix = postgres and "EXISTS (SELECT 1 FROM jsonb_array_elements(COALESCE(" .. alias .. ".document::jsonb -> ? -> 'p', '[]'::jsonb)) h WHERE h.value -> 'ref' ->> 0 = 'principal' AND h.value -> 'ref' ->> 1 IN ("
                or "EXISTS (SELECT 1 FROM json_each(json_extract(" .. alias .. ".document, ?)) h WHERE json_extract(h.value, '$.ref[0]') = 'principal' AND json_extract(h.value, '$.ref[1]') IN ("
        end
        local marks: { string } = {}
        for _, principal in ipairs(principals) do marks[#marks + 1] = "?"; args[#args + 1] = principal end
        return prefix .. table.concat(marks, ",") .. "))"
    end
    local parts: { string } = {}
    for _, holder in ipairs(list) do
        if rules.fixed(holder, caller) then return { sql = "1=1", args = {} }, nil end
        if holder.field then parts[#parts + 1] = held(fields[holder.field] :: types.Field) end
    end
    return { sql = #parts > 0 and "(" .. table.concat(parts, " OR ") .. ")" or "1=0", args = args }, nil
end

-- Candidate lookups evaluate visibility on the canonical Work item row (alias r).
function M.item_visibility(board: types.Board): (types.Condition?, error?)
    local rule, caller = board.compiled.visibility, board.caller
    if not rule or (caller and caller.admin and rule.bypass == "admin") then return { sql = "1 = 1", args = {} }, nil end
    if not caller then return nil, unavailable("caller authority is unavailable") end
    local args: { unknown } = {}
    local postgres = board.dialect == "postgres"
    local function value(field: types.Field): string
        args[#args + 1] = postgres and tostring(field.id) or ("$." .. field.id .. ".p")
        return postgres and "(r.document::jsonb -> ? ->> 'p')" or "json_extract(r.document, ?)"
    end
    local parts: { string } = { value(board.model.fields[rule.field]) .. " IS NULL" }
    for _, level in ipairs(rule.levels) do
        local level_sql = value(board.model.fields[rule.field]) .. " = ?"
        args[#args + 1] = level.id
        local holders, err = M.holders_condition(board, level.holders, "r", board.model.fields)
        if err or not holders then return nil, err end
        for _, arg in ipairs(holders.args) do args[#args + 1] = arg end
        parts[#parts + 1] = "(" .. level_sql .. " AND (" .. holders.sql .. "))"
    end
    if #args > 4094 then return nil, unavailable("visibility exceeds its bound of 4096 parameters") end
    return { sql = "(" .. table.concat(parts, " OR ") .. ")", args = args }, nil
end

function M.life_condition(trashed: boolean?): types.Condition
    return { sql = trashed and "i.life IN (?, ?)" or "i.life = ?", args = trashed and { "live", "trashed" } or { "live" } }
end

function M.awaiting_condition(tx: storage.Executor, board: types.Board, actor: string, alias: string): (types.Condition?, error?)
    local rows, err = item_repo.live_process_generations(tx, board.board_id)
    if err then return nil, errors.wrap(err, "awaited processes read failed") end
    local parts: { string } = {}
    local args: { unknown } = { board.board_id }
    for _, row in ipairs(rows or {}) do
        local item_type, terr = codec.need(row, "type")
        if terr then return nil, terr end
        local generation, gerr = codec.need_int(row, "process_generation")
        if gerr then return nil, gerr end
        local model, merr = schema_repo.process_model(tx, board, { type = item_type :: string, process_generation = generation :: integer })
        if merr or not model then return nil, merr end
        local process = model.processes[model.item_types[item_type :: string].process]
        for _, state in ipairs(process.states) do
            local rule = approvals.rule(state)
            if rule then
                local condition, cerr = M.holders_condition(board, approvals.holders(rule.from), "aw", model.fields)
                if cerr or not condition then return nil, cerr end
                local part = "(aw.type=? AND aw.process_generation=? AND aw.state=? AND (" .. condition.sql .. ")"
                args[#args + 1] = item_type
                args[#args + 1] = generation
                args[#args + 1] = state.id
                for _, arg in ipairs(condition.args) do args[#args + 1] = arg end
                if rule.prevent_self then
                    local entrant = board.dialect == "postgres" and "(aw.process_data::jsonb ->> 'entered_by')" or "json_extract(aw.process_data, '$.entered_by')"
                    part = part .. " AND " .. entrant .. " <> ?"
                    args[#args + 1] = actor
                end
                parts[#parts + 1] = part .. ")"
            end
        end
    end
    if #parts == 0 then return { sql = "1=0", args = {} }, nil end
    return { sql = "EXISTS (SELECT 1 FROM kickside_work_item aw WHERE aw.board_id=? AND aw.item_id=" .. alias .. ".item_id AND aw.life='live' AND (" .. table.concat(parts, " OR ") .. "))", args = args }, nil
end

function M.working_links(links: { [string]: boolean }?): (types.Condition?, error?)
    local params: { unknown } = {}
    local clauses: { string } = {}
    local changed: { string } = {}
    for key, present in pairs(links or {}) do
        local board_id, from, kind, to_board, to_id = key:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
        if not board_id then return nil, errors.new({ kind = errors.INTERNAL, message = "working link identity is malformed", details = { code = "row_corrupt" } }) end
        changed[#changed + 1] = "(CAST(? AS text),CAST(? AS text),CAST(? AS text),CAST(? AS text),CAST(? AS text),CAST(? AS bigint))"
        for _, value in ipairs({ board_id, from, kind, to_board, to_id }) do params[#params + 1] = value end
        params[#params + 1] = present and 1 or 0
    end
    if #changed > 0 then
        clauses[#clauses + 1] = "changed_links(board_id,from_id,type,to_board_id,to_id,present) AS (VALUES " .. table.concat(changed, ",") .. ")"
        clauses[#clauses + 1] = "working_links AS (SELECT board_id,from_id,type,to_board_id,to_id FROM changed_links WHERE present = 1 UNION ALL SELECT board_id,from_id,type,to_board_id,to_id FROM kickside_work_link l WHERE NOT EXISTS (SELECT 1 FROM changed_links c WHERE c.board_id = l.board_id AND c.from_id = l.from_id AND c.type = l.type AND c.to_board_id = l.to_board_id AND c.to_id = l.to_id))"
    else clauses[#clauses + 1] = "working_links AS (SELECT board_id,from_id,type,to_board_id,to_id FROM kickside_work_link)" end
    return { sql = table.concat(clauses, ", "), args = params }, nil
end

function M.working_overlay(board: types.Board, dialect: string, working: storage.WorkingState): (types.Condition?, error?)
    local items = working.items
    local ids: { string } = {}
    for id in pairs(items) do ids[#ids + 1] = id end
    table.sort(ids)
    local params: { unknown } = {}
    local entries: { string } = {}
    local layout = tables.layout(board.compiled)
    local t = tables.of(board.board_id, layout)
    for _, id in ipairs(ids) do
        local virtual = declaration.copy(items[id] :: types.Item)
        local patches = formula.evaluate(board, virtual)
        document.apply_patch(virtual.document, patches)
        local row, err = tables.row(board, virtual, layout)
        if err then return nil, err end
        entries[#entries + 1] = "(CAST(? AS text), CAST(? AS text))"
        params[#params + 1], params[#params + 2] = id, values.canonical(row)
    end
    local function extract(section: string, column: string, numeric: boolean): string
        local expression: string
        if dialect == "postgres" then expression = "(c.data::jsonb -> '" .. section .. "' ->> '" .. column .. "')"
        else expression = "json_extract(c.data, '$." .. section .. "." .. column .. "')" end
        return numeric and "CAST(" .. expression .. " AS bigint)" or expression
    end
    local columns: { string } = { "item_id" }
    local selected: { string } = { "c.item_id" }
    for _, column in ipairs(t.system) do
        columns[#columns + 1] = column.name
        selected[#selected + 1] = extract("system", column.name, column.kind == "int") .. " AS " .. column.name
    end
    for _, column in ipairs(layout.columns) do
        columns[#columns + 1] = column.column
        selected[#selected + 1] = extract("values", column.column, column.kind == "number") .. " AS " .. column.column
    end
    local projected: { string } = {}
    for _, column in ipairs(columns) do projected[#projected + 1] = "i." .. column end
    local sets: string
    if dialect == "postgres" then
        sets = "SELECT c.item_id, j.key AS col, k.value AS value_key FROM changed c CROSS JOIN LATERAL jsonb_each(c.data::jsonb -> 'sets') j CROSS JOIN LATERAL jsonb_array_elements_text(j.value) k(value)"
    else sets = "SELECT c.item_id, j.key AS col, k.value AS value_key FROM changed c, json_each(c.data, '$.sets') j, json_each(j.value) k" end
    local clauses = {
        "changed(item_id, data) AS (VALUES " .. table.concat(entries, ", ") .. ")",
        "working_items AS (SELECT " .. table.concat(selected, ", ") .. " FROM changed c UNION ALL SELECT " .. table.concat(projected, ", ") .. " FROM " .. t.names.item .. " i WHERE i.item_id NOT IN (SELECT item_id FROM changed))",
        "working_set AS (" .. sets .. " UNION ALL SELECT item_id, col, value_key FROM " .. t.names.set .. " WHERE item_id NOT IN (SELECT item_id FROM changed))",
    }
    local linked, lerr = M.working_links(working.links)
    if lerr or not linked then return nil, lerr end
    clauses[#clauses + 1] = linked.sql
    for _, value in ipairs(linked.args) do params[#params + 1] = value end
    return { sql = "WITH " .. table.concat(clauses, ", "), args = params }, nil
end

function M.group_batch(ex: storage.Executor, seek: storage.GroupSeek, nulls: boolean,
    key: storage.GroupKey?, id: string?, limit: integer): ({ types.Row }?, error?)
    local statement, args = seek(nulls, key, id, limit)
    return ex:query(statement, args)
end

function M.candidates(ids: { string }): types.Condition
    if #ids == 0 then return { sql = "1 = 0", args = {} } end
    local marks: { string } = {}
    local args: { unknown } = {}
    for i, id in ipairs(ids) do marks[i], args[i] = "?", id end
    return { sql = "i.item_id IN (" .. table.concat(marks, ",") .. ")", args = args }
end

function M.present(column: string): types.Condition
    return { sql = "i." .. column .. " IS NOT NULL", args = {} }
end

return M
