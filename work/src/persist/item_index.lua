-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local codec = require("codec")
local item_repo = require("item_repo")
local generated = require("generated")
local bulk = require("bulk")
local visibility_repo = require("visibility_repo")
local storage = require("storage")
local tables = require("tables")
local types = require("types")

local need, need_int = codec.need, codec.need_int

local M = {}

function M.exceeds_wip(db: storage.Executor, board_id: string, state: string, limit: integer, delta: integer): (boolean, error?)
    local maximum = limit - delta + 1
    if maximum <= 0 then return delta > limit, nil end
    local names = generated.names(board_id)
    local rows, err = db:query("SELECT (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.item
        .. " WHERE life = 'live' AND state = $1 ORDER BY item_id LIMIT $2) root)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = $3 ORDER BY value_key, item_id LIMIT $2) regional) AS n",
        { state, maximum, tables.region_column("live", state) })
    if err then return false, err end
    local count, decode_err = codec.need_int(rows and rows[1], "n")
    if decode_err or not count then return false, decode_err end
    return count + delta > limit, nil
end

function M.has_items(db: storage.Executor, board_id: string): (boolean, error?)
    local rows, err = db:query("SELECT 1 FROM " .. generated.names(board_id).item .. " ORDER BY item_id LIMIT 1", {})
    return rows ~= nil and #rows > 0, err
end

function M.state_usage(db: storage.Executor, board_id: string, targets: { types.StateUsageTarget }): ({ [string]: { [string]: integer } }?, error?)
    local usage: { [string]: { [string]: integer } } = {}
    if #targets == 0 then return usage, nil end
    local names = generated.names(board_id)
    local tuples: { string } = {}
    local params: storage.SqlParams = {}
    for i, target in ipairs(targets) do
        local before = #params
        params[before + 1] = target.item_type
        params[before + 2] = target.state
        params[before + 3] = tables.region_column("live", target.state)
        params[before + 4] = tables.region_column("trashed", target.state)
        tuples[i] = string.format("($%d, $%d, $%d, $%d)", before + 1, before + 2, before + 3, before + 4)
    end
    -- Index order keeps exact counts on the matching range even for common states.
    local rows, err = db:query("WITH affected(item_type, state, live_col, trashed_col) AS (VALUES " .. table.concat(tuples, ", ")
        .. ") SELECT a.item_type, a.state, (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.item
        .. " WHERE type = a.item_type AND state = a.state ORDER BY item_id) root)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = a.live_col AND value_key = a.item_type ORDER BY item_id) live)"
        .. " + (SELECT COUNT(*) FROM (SELECT 1 FROM " .. names.set
        .. " WHERE col = a.trashed_col AND value_key = a.item_type ORDER BY item_id) trashed) AS n FROM affected a", params)
    if err then return nil, errors.wrap(err, "state usage read failed") end
    for _, row in ipairs(rows or {}) do
        local item_type, terr = need(row, "item_type")
        if terr or item_type == nil then return nil, terr end
        local state, serr = need(row, "state")
        if serr or state == nil then return nil, serr end
        local n, nerr = need_int(row, "n")
        if nerr or n == nil then return nil, nerr end
        if not usage[item_type] then usage[item_type] = {} end
        usage[item_type][state] = n
    end
    return usage, nil
end

function M.type_used(db: storage.Executor, board_id: string, item_type: string): (boolean, error?)
    local rows, err = db:query("SELECT 1 FROM " .. generated.names(board_id).item .. " WHERE type = $1 ORDER BY state, item_id LIMIT 1", { item_type })
    return rows ~= nil and #rows > 0, err
end

function M.page_type_state(db: storage.Executor, board_id: string, item_type: string, state: string, after: string, limit: integer): ({ types.Row }?, error?)
    return db:query("SELECT state, item_id FROM " .. generated.names(board_id).item
        .. " WHERE type = $1 AND (state, item_id) > ($2, $3) ORDER BY state, item_id LIMIT $4", { item_type, state, after, limit })
end

function M.board_counts(db: storage.Executor, filters: { { board_id: string, condition: types.Condition } }): ({ types.Row }?, error?)
    if #filters == 0 then return {}, nil end
    local statements: { string } = {}
    local args: { unknown } = {}
    for _, filter in ipairs(filters) do
        local id, condition = filter.board_id, filter.condition
        statements[#statements + 1] = [[SELECT ? AS board_id,
            (SELECT digest FROM kickside_work_board WHERE board_id = ?) AS digest,
            COUNT(CASE WHEN i.life = 'live' THEN 1 END) AS item_count,
            COUNT(CASE WHEN i.life = 'live' AND i.category NOT IN ('completed','canceled') THEN 1 END) AS open_count,
            COUNT(CASE WHEN i.life = 'live' AND i.category = 'completed' THEN 1 END) AS completed_count,
            COUNT(CASE WHEN i.life = 'trashed' THEN 1 END) AS trashed_count
            FROM ]] .. generated.names(id).item .. [[ i JOIN kickside_work_item r ON r.board_id = ? AND r.item_id = i.item_id
            WHERE (]] .. condition.sql .. ")"
        args[#args + 1] = id
        args[#args + 1] = id
        args[#args + 1] = id
        for _, value in ipairs(condition.args) do args[#args + 1] = value end
    end
    local n = 0
    local statement = table.concat(statements, " UNION ALL "):gsub("%?", function(): string n = n + 1; return "$" .. n end)
    return db:query(statement, args)
end

-- The generated ancestor key follows the materialized path even if a parent is no longer live.
function M.live_subtree(db: storage.Executor, root: types.Item, limit: integer, dialect: string): ({ storage.SubtreeMember }?, error?)
    local ancestors = generated.names(root.board_id).set
    local prefix = "SELECT i.item_id, i.parent_id, length(i.path) AS path_length FROM " .. ancestors .. " s CROSS JOIN "
    local item = "i.board_id = $1 AND i.item_id = s.item_id AND i.life = 'live'"
    local ancestor = "s.col = 'path_under' AND s.value_key = $2"
    local statement = prefix .. "kickside_work_item i WHERE " .. item .. " AND " .. ancestor
    if dialect == "postgres" then
        -- Seek the composite primary key before checking exact identity and life.
        -- With stale board statistics an equality lookup can scan the board for each descendant.
        statement = prefix .. [[LATERAL (
            SELECT board_id, item_id, parent_id, path, life FROM kickside_work_item
            WHERE (board_id, item_id) >= ($1, s.item_id)
            ORDER BY board_id, item_id LIMIT 1
        ) i WHERE ]] .. item .. " AND " .. ancestor
    end
    local descendants, err = db:query(statement .. " ORDER BY s.item_id LIMIT $3", { root.board_id, root.item_id, limit - 1 })
    if err or not descendants then return nil, err end

    -- The index supplies ID order. Append complete layers to keep parents before their children.
    local layers: { [integer]: { storage.SubtreeMember } } = {}
    local last = #root.path
    for _, row in ipairs(descendants) do
        local length = row.path_length :: integer
        local layer = layers[length] or {}
        layer[#layer + 1] = { item_id = row.item_id :: string, parent_id = row.parent_id :: string? }
        layers[length] = layer
        last = math.max(last, length)
    end
    local rows: { storage.SubtreeMember } = { { item_id = root.item_id, parent_id = root.parent_id } }
    for length = #root.path + 1, last do
        for _, row in ipairs(layers[length] or {}) do rows[#rows + 1] = row end
    end
    return rows, nil
end

function M.candidates(ids: { string }): types.Condition
    if #ids == 0 then return { sql = "1 = 0", args = {} } end
    local marks: { string } = {}
    local args: { unknown } = {}
    for i, id in ipairs(ids) do marks[i], args[i] = "?", id end
    return { sql = "i.item_id IN (" .. table.concat(marks, ",") .. ")", args = args }
end

function M.match(ex: storage.Executor, board_id: string, fragment: types.Condition, ids: { string },
    overlay: types.Condition?, matched: { [string]: boolean }?): ({ [string]: boolean }?, error?)
    local names = generated.names(board_id)
    local predicate = fragment.sql
    local candidates = M.candidates(ids)
    local args: { unknown } = {}
    if overlay then
        for _, value in ipairs(overlay.args) do args[#args + 1] = value end
        predicate = predicate:gsub(names.item, "working_items"):gsub(names.set, "working_set"):gsub("kickside_work_link", "working_links")
    end
    for _, value in ipairs(fragment.args) do args[#args + 1] = value end
    for _, value in ipairs(candidates.args) do args[#args + 1] = value end
    local source = overlay and "working_items" or names.item
    local statement = (overlay and overlay.sql .. " " or "") .. "SELECT i.item_id FROM " .. source
        .. " i WHERE (" .. predicate .. ") AND " .. candidates.sql
    local n = 0
    statement = statement:gsub("%?", function(): string n = n + 1; return "$" .. n end)
    local rows, err = ex:query(statement, args)
    if err then return nil, err end
    local selected: { [string]: boolean } = matched or {}
    for _, row in ipairs(rows or {}) do
        local id, decode_err = codec.need(row, "item_id")
        if decode_err or not id then return nil, decode_err end
        selected[id] = true
    end
    return selected, nil
end

function M.filter(tx: storage.Executor, board: types.Board, rows: { types.Item }, fragment: types.Condition, per: integer): ({ types.Item }?, error?)
    local out: { types.Item } = {}
    local matched: { [string]: boolean } = {}
    for first = 1, #rows, per do
        local ids: { string } = {}
        for i = first, math.min(first + per - 1, #rows) do ids[#ids + 1] = rows[i].item_id end
        local _, ferr = M.match(tx, board.board_id, fragment, ids, nil, matched)
        if ferr then return nil, ferr end
    end
    for _, row in ipairs(rows) do if matched[row.item_id] then out[#out + 1] = row end end
    return out, nil
end

local function write_batch(tx: storage.Executor, board: types.Board, ids: { string }, per: integer): error?
    local items, err = item_repo.many(tx, board.board_id, ids, per)
    if err or not items then return err end
    local l = tables.layout(board.compiled)
    local rows: { types.IndexRow } = {}
    local gone: { string } = {}
    for _, item in ipairs(items) do
        if item.life == "purged" then gone[#gone + 1] = item.item_id
        else
            local _, aerr = visibility_repo.record(tx, board, item)
            if aerr then return aerr end
            local row, rerr = tables.row(board, item, l)
            if rerr or not row then return rerr end
            rows[#rows + 1] = row
        end
    end
    local t = generated.spec(board.board_id, l)
    _, err = bulk.delete_in(tx, t.names.item, nil, {}, "item_id", gone, per)
    if not err then
        -- Retire usage immediately. Other set values remain on the retention path.
        _, err = bulk.delete_in(tx, t.names.set, "col LIKE 'region!_%' ESCAPE '!'", {}, "item_id", gone, per)
    end
    if not err then err = generated.write_rows(tx, t, rows, per) end
    return err
end

function M.write(tx: storage.Executor, board: types.Board, ids: { string }, per: integer): (boolean?, error?)
    for first = 1, #ids, per do
        local chunk: { string } = {}
        for i = first, math.min(first + per - 1, #ids) do chunk[#chunk + 1] = ids[i] end
        local err = write_batch(tx, board, chunk, per)
        if err then return nil, err end
    end
    return true, nil
end

function M.principals(db: storage.Executor, board_id: string, column: string, is_set: boolean, limit: integer): ({ string }?, error?)
    local names = generated.names(board_id)
    local statement = is_set and ("SELECT DISTINCT value_key AS principal FROM " .. names.set .. " WHERE col=$1 LIMIT $2")
        or ("SELECT DISTINCT " .. column .. " AS principal FROM " .. names.item .. " WHERE " .. column .. " IS NOT NULL LIMIT $1")
    local rows, err = db:query(statement, is_set and { column, limit } or { limit })
    if err then return nil, errors.wrap(err, "predicate principals read failed") end
    local out: { string } = {}
    for i, row in ipairs(rows or {}) do
        local principal, decode_err = codec.need(row, "principal")
        if decode_err or not principal then return nil, decode_err end
        out[i] = principal
    end
    return out, nil
end

return M
