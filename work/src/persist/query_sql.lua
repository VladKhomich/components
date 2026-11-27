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

local COMPARISON: { [string]: string } = { eq = "=", lt = "<", lte = "<=", gt = ">", gte = ">=" }

local function marks(n: integer, separator: string?): string
    local out: { string } = {}
    for i = 1, n do out[i] = "?" end
    return table.concat(out, separator or ", ")
end

local function set_condition(name: string, row: string, column: string, op: string, values: { unknown }): types.Condition
    local args: { unknown } = { column }
    if op == "is_null" then
        local rows = "SELECT 1 FROM " .. name .. " s WHERE s.item_id = " .. row .. ".item_id AND s.col = ?"
        return { sql = (values[1] and "NOT EXISTS (" or "EXISTS (") .. rows .. ")", args = args, residual = true }
    end
    for _, value in ipairs(values) do args[#args + 1] = value end
    local members = "s.col = ? AND s.value_key IN (" .. marks(#values) .. "))"
    if op == "nin" then
        return { sql = "NOT EXISTS (SELECT 1 FROM " .. name .. " s WHERE s.item_id = " .. row .. ".item_id AND " .. members,
            args = args, residual = true }
    end
    return { sql = row .. ".item_id IN (SELECT s.item_id FROM " .. name .. " s WHERE " .. members, args = args }
end

local function column_condition(col: string, op: string, values: { unknown }, upper: string?, position: string): types.Condition
    local comparison = COMPARISON[op]
    if comparison then return { sql = col .. " " .. comparison .. " ?", args = values } end
    if op == "is_null" then return { sql = col .. (values[1] and " IS NULL" or " IS NOT NULL"), args = {} } end
    if op == "neq" then return { sql = "(" .. col .. " IS NULL OR " .. col .. " <> ?)", args = values, residual = true } end
    if op == "in" then return { sql = col .. " IN (" .. marks(#values) .. ")", args = values } end
    if op == "nin" then
        return { sql = "(" .. col .. " IS NULL OR " .. col .. " NOT IN (" .. marks(#values) .. "))", args = values, residual = true }
    end
    if op == "between" then return { sql = "(" .. col .. " >= ? AND " .. col .. " <= ?)", args = values } end
    if op == "starts_with" then
        if upper then return { sql = "(" .. col .. " >= ? AND " .. col .. " < ?)", args = { values[1], upper } } end
        return { sql = col .. " >= ?", args = values }
    end
    return { sql = position .. "(" .. col .. ", ?) > 0", args = values, residual = true }
end

local function history(asked: types.HistoryPredicate, env: storage.PredicateRender, row: string): types.Condition
    local field_id, by, from, to, held = asked.field_id, asked.by, asked.from, asked.to, asked.held
    local args: { unknown } = {}
    -- rows opens the change rows of this field of this item under alias.
    local function rows(alias: string): string
        args[#args + 1] = env.board_id
        args[#args + 1] = "i:"
        args[#args + 1] = field_id
        return "SELECT 1 FROM kickside_work_change " .. alias .. " WHERE " .. alias .. ".board_id = ? AND " .. alias
            .. ".subject = (? || " .. row .. ".item_id) AND " .. alias .. ".field_id = ?"
    end
    local function bind(text: string, value: unknown): string
        args[#args + 1] = value
        return text
    end
    local parts: { string } = {}
    local field = field_id == -1 and "state" or field_id == -2 and "category" or tostring(field_id)
    local function identity(value: string): string
        return (field_id == -1 or field_id == -2) and value:sub(2, -2) or value
    end
    if held and asked.intervals then
        local q = "SELECT 1 FROM kickside_work_interval v WHERE v.board_id = ? AND v.item_id = " .. row .. ".item_id AND v.field_id = ? AND v.value_key = ?"
        local key = identity(held)
        args = { env.board_id, field, key }
        -- Seek the bounded index key, then compare the full value for exact equality.
        if env.dialect == "postgres" then q = q .. bind(" AND md5(v.value_key) = md5(CAST(? AS text))", key) end
        if from then q = q .. bind(" AND v.started_at <= ?", to) .. bind(" AND (v.ended_at IS NULL OR v.ended_at > ?)", from) end
        if by then q = q .. bind(" AND v.actor = ?", by) end
        return { sql = "EXISTS (" .. q .. ")", args = args, residual = true }
    elseif not held then
        if asked.intervals then
            args = { env.board_id, field }
            local q = [[SELECT 1 FROM (
                SELECT board_id,item_id,field_id,before_key AS before_value,value_key AS after_value,actor,started_at AS at
                FROM kickside_work_interval WHERE changed=1
                UNION ALL
                SELECT board_id,item_id,field_id,value_key AS before_value,end_value AS after_value,ended_by AS actor,ended_at AS at
                FROM kickside_work_interval WHERE end_seq IS NOT NULL
            ) v WHERE v.board_id=? AND v.item_id=]] .. row .. ".item_id AND v.field_id=?"
            if asked.after then q = q .. bind(" AND v.after_value=?", identity(asked.after)) end
            if asked.before then q = q .. bind(" AND v.before_value=?", identity(asked.before)) end
            if by then q = q .. bind(" AND v.actor=?", by) end
            if from then q = q .. bind(" AND v.at>=?", from) .. bind(" AND v.at<=?", to) end
            return { sql = "EXISTS (" .. q .. ")", args = args, residual = true }
        end
        local q = rows("h")
        if asked.before then q = q .. bind(" AND h.before = ?", asked.before) end
        if asked.after then q = q .. bind(" AND h.after = ?", asked.after) end
        if by then q = q .. bind(" AND h.actor = ?", by) end
        if from then q = q .. bind(" AND h.at >= ?", from) .. bind(" AND h.at <= ?", to) end
        parts[1] = "EXISTS (" .. q .. ")"
    elseif not from then
        local q = rows("h") .. bind(" AND h.after = ?", held)
        if by then q = q .. bind(" AND h.actor = ?", by) end
        parts[1] = "EXISTS (" .. q .. ")"
        if not by then
            parts[2] = "EXISTS (" .. rows("h") .. bind(" AND h.before = ?", held) .. ")"
        end
    else
        local set = rows("h") .. bind(" AND h.after = ?", held) .. bind(" AND h.at <= ?", to)
        if by then set = set .. bind(" AND h.actor = ?", by) end
        local later = rows("n") .. " AND (n.seq > h.seq OR (n.seq = h.seq AND n.n > h.n))" .. bind(" AND n.at < ?", from)
        parts[1] = "EXISTS (" .. set .. " AND NOT EXISTS (" .. later .. "))"
        if not by then
            local ended = rows("h") .. bind(" AND h.before = ?", held) .. bind(" AND h.at >= ?", from)
            local earlier = rows("n") .. " AND (n.seq < h.seq OR (n.seq = h.seq AND n.n < h.n))" .. bind(" AND n.at > ?", to)
            parts[2] = "EXISTS (" .. ended .. " AND NOT EXISTS (" .. earlier .. "))"
        end
    end
    return { sql = "(" .. table.concat(parts, " OR ") .. ")", args = args, residual = true }
end

local function quantified(q: string, statement: string, args: { unknown }, visibility: types.Condition?, inner: types.Condition?): types.Condition
    if visibility then
        statement = statement .. " AND (" .. visibility.sql .. ")"
        for _, arg in ipairs(visibility.args) do args[#args + 1] = arg end
    end
    if inner then
        statement = statement .. (q == "every" and " AND ((" .. inner.sql .. ") IS NOT TRUE)" or " AND (" .. inner.sql .. ")")
        for _, arg in ipairs(inner.args) do args[#args + 1] = arg end
    end
    return { sql = (q == "some" and "EXISTS (" or "NOT EXISTS (") .. statement .. ")", args = args,
        incomplete = inner and inner.incomplete, residual = true }
end

local function relation(node: types.RelationPredicate, env: storage.PredicateRender, row: string, hop: integer,
    target: string, visibility: types.Condition?, inner: types.Condition?): types.Condition
    local q = node.q
    if node.children then
        return quantified(q, "SELECT 1 FROM " .. env.names.item .. " " .. target .. " WHERE "
            .. target .. ".parent_id = " .. row .. ".item_id AND " .. target .. ".life = 'live'", {}, visibility, inner)
    end
    local link = node.relation :: types.Relation
    local me = row .. ".item_id"
    local l = "l" .. hop
    local board, from, to_board, to = l .. ".board_id", l .. ".from_id", l .. ".to_board_id", l .. ".to_id"
    local kind = l .. ".type"
    local id = env.board_id

    -- local_links and foreign_links state which link rows touch this item,
    -- within the board and across boards; other is the item at the far end.
    local other: string, local_links: string, foreign_links: string
    local local_args: { unknown }, foreign_args: { unknown }
    if link.symmetric then
        other = "CASE WHEN " .. from .. " = " .. me .. " THEN " .. to .. " ELSE " .. from .. " END"
        local_links = board .. " = ? AND " .. to_board .. " = ? AND (" .. from .. " = " .. me .. " OR " .. to .. " = " .. me .. ")"
        local_args = { id, id }
        foreign_links = "((" .. board .. " = ? AND " .. from .. " = " .. me .. " AND " .. to_board .. " <> ?) OR (" .. to_board .. " = ? AND " .. to .. " = " .. me .. " AND " .. board .. " <> ?))"
        foreign_args = { id, id, id, id }
    elseif node.dir == "outward" then
        other = to
        local_links = board .. " = ? AND " .. from .. " = " .. me .. " AND " .. to_board .. " = ?"
        local_args = { id, id }
        foreign_links = board .. " = ? AND " .. from .. " = " .. me .. " AND " .. to_board .. " <> ?"
        foreign_args = { id, id }
    else
        other = from
        local_links = to_board .. " = ? AND " .. to .. " = " .. me .. " AND " .. board .. " = ?"
        local_args = { id, id }
        foreign_links = to_board .. " = ? AND " .. to .. " = " .. me .. " AND " .. board .. " <> ?"
        foreign_args = { id, id }
    end

    local statement = "SELECT 1 FROM kickside_work_link " .. l .. " JOIN " .. env.names.item .. " " .. target .. " ON " .. target .. ".item_id = " .. other
        .. " WHERE " .. local_links .. " AND " .. kind .. " = ? AND " .. target .. ".life = ?"
    local_args[#local_args + 1], local_args[#local_args + 2] = link.id, "live"
    local result = quantified(q, statement, local_args, visibility, inner)
    if q == "some" then return result end
    local unknown_end = "SELECT 1 FROM kickside_work_link " .. l .. " WHERE " .. foreign_links .. " AND " .. kind .. " = ?"
    for _, arg in ipairs(foreign_args) do local_args[#local_args + 1] = arg end
    local_args[#local_args + 1] = link.id
    return { sql = "(" .. result.sql .. " AND NOT EXISTS (" .. unknown_end .. "))", args = local_args, residual = true }
end

local function render(node: types.Predicate, env: storage.PredicateRender, row: string, hop: integer): (types.Condition?, error?)
    local position = env.dialect == "postgres" and "strpos" or "instr"
    if node.kind == "column" or node.kind == "id" then
        return column_condition(row .. "." .. node.column, node.op, node.values, node.upper, position), nil
    elseif node.kind == "set" then
        return set_condition(env.names.set, row, node.column, node.op, node.values), nil
    elseif node.kind == "state" then
        return { sql = row .. "." .. node.column .. " = ?", args = { node.value } }, nil
    elseif node.kind == "member" then
        local keys = node.keys
        if #keys == 0 then return { sql = "1=0", args = {} }, nil end
        if node.set then return set_condition(env.names.set, row, node.column, "in", keys), nil end
        return { sql = row .. "." .. node.column .. " IN (" .. marks(#keys) .. ")", args = keys }, nil
    elseif node.kind == "history" then
        return history(node, env, row), nil
    elseif node.kind == "relation" then
        local target = "t" .. (hop + 1)
        local visibility: types.Condition? = nil
        if env.visibility then
            local condition, err = env.visibility(target)
            if err or not condition then return nil, err end
            visibility = condition
        end
        local inner: types.Condition? = nil
        if node.where then
            local condition, err = render(node.where :: types.Predicate, env, target, hop + 1)
            if err or not condition then return nil, err end
            if condition.incomplete and node.q ~= "some" then
                return { sql = "1=0", args = {}, incomplete = true, residual = true }, nil
            end
            inner = condition
        end
        return relation(node, env, row, hop + 1, target, visibility, inner), nil
    elseif node.kind == "awaiting" then
        local awaiting = env.awaiting :: (string) -> (types.Condition?, error?)
        local condition, err = awaiting(row)
        if err or not condition then return nil, err end
        condition.residual = true
        return condition, nil
    elseif node.kind == "match" then
        local ids = node.ids
        local statement = #ids == 0 and "1 = 0" or row .. ".item_id IN (" .. marks(#ids, ",") .. ")"
        return { sql = statement, args = ids, incomplete = node.incomplete }, nil
    elseif node.kind == "scope" then
        local scope = node.scope
        local columns: { string } = {}
        local args: { unknown } = { env.board_id }
        for _, column in ipairs(scope.match) do
            columns[#columns + 1] = position .. "(s." .. column .. ", ?) > 0"
            args[#args + 1] = node.text
        end
        local statement = "EXISTS (SELECT 1 FROM " .. scope.table .. " s WHERE s." .. scope.board_column .. " = ? AND s."
            .. scope.item_column .. " = " .. row .. ".item_id AND (" .. table.concat(columns, " OR ") .. "))"
        return { sql = statement, args = args, residual = true }, nil
    elseif node.kind == "not" then
        local inner, err = render(node.child :: types.Predicate, env, row, hop)
        if err or not inner then return nil, err end
        if inner.incomplete then return { sql = "1=0", args = {}, incomplete = true }, nil end
        return { sql = "((" .. inner.sql .. ") IS NOT TRUE)", args = inner.args, residual = true }, nil
    end
    local parts: { string } = {}
    local args: { unknown } = {}
    local residual = false
    local incomplete: boolean? = nil
    for i, child in ipairs(node.children) do
        local inner, err = render(child :: types.Predicate, env, row, hop)
        if err or not inner then return nil, err end
        parts[i] = inner.sql
        for _, value in ipairs(inner.args) do args[#args + 1] = value end
        residual = residual or inner.residual == true
        incomplete = incomplete or inner.incomplete
    end
    return { sql = "(" .. table.concat(parts, node.kind == "and" and " AND " or " OR ") .. ")",
        args = args, residual = residual, incomplete = incomplete }, nil
end

function M.render(node: types.Predicate, env: storage.PredicateRender): (types.Condition?, error?)
    return render(node, env, env.alias or "i", 0)
end

local function unavailable(message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, retryable = false, message = message, details = { code = "contract_unavailable" } })
end

-- The host visibility clause has its own bound across the root and graph peers.
function M.visibility(board: types.Board, dialect: string): types.VisibilityCondition
    local tree = rules.visibility_tree(board)
    local actor = board.caller and board.caller.principal.id
    local names = tables.names(board.board_id)
    local remaining = 4096
    local function compile(raw: unknown, alias: string): (types.Condition?, error?)
        local node = raw :: { [string]: unknown }
        local connective = node["or"] and "or" or node["and"] and "and" or nil
        if not connective then
            local predicate, err = predicates.compile(board.compiled, board.board_id, actor, raw)
            if err or not predicate then return nil, unavailable("visibility cannot compile") end
            local leaf, render_err = render(predicate, { names = names, dialect = dialect, board_id = board.board_id }, alias, 0)
            if render_err or not leaf then return nil, unavailable("visibility cannot compile") end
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

local function holders_condition(board: types.Board, list: { types.Holder }, alias: string, fields: { [string]: types.Field }): (types.Condition?, error?)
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
        local holders, err = holders_condition(board, level.holders, "r", board.model.fields)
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
                local condition, cerr = holders_condition(board, approvals.holders(rule.from), "aw", model.fields)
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

function M.present(column: string): types.Condition
    return { sql = "i." .. column .. " IS NOT NULL", args = {} }
end

return M
