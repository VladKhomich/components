-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local bulk = require("bulk")
local json = require("json")
local sql = require("sql")
local codec = require("codec")
local storage = require("storage")
local types = require("types")

local M = {}

local function item_rows(rows: { types.Row }): ({ types.Item }?, error?)
    local items: { types.Item } = {}
    for _, row in ipairs(rows) do
        local item, err = codec.item(row)
        if err or not item then return nil, err end
        items[#items + 1] = item
    end
    return items, nil
end

function M.get(db: storage.Executor, board_id: string, item_id: string): (types.Item?, error?)
    local rows, err = db:query("SELECT * FROM kickside_work_item WHERE board_id = $1 AND item_id = $2", { board_id, item_id })
    if err then return nil, errors.wrap(err, "item read failed") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return codec.item(row)
end

-- items reads the given items of a board, one statement per chunk.
function M.many(db: storage.Executor, board_id: string, ids: { string }, per: integer): ({ types.Item }?, error?)
    local out: { types.Item } = {}
    for first = 1, #ids, per do
        local params: storage.SqlParams = { board_id }
        local marks: { string } = {}
        for i = first, math.min(first + per - 1, #ids) do
            params[#params + 1] = ids[i]
            marks[#marks + 1] = "$" .. #params
        end
        local rows, err = db:query("SELECT * FROM kickside_work_item WHERE board_id = $1 AND item_id IN (" .. table.concat(marks, ", ") .. ")", params)
        if err then return nil, errors.wrap(err, "item read failed") end
        local items, ierr = item_rows(rows or {})
        if ierr then return nil, ierr end
        for _, item in ipairs(items or {}) do out[#out + 1] = item end
    end
    return out, nil
end

-- load returns an item through cache, reading and caching it on a miss.
function M.load(db: storage.Executor, board_id: string, cache: { [string]: types.Item }, item_id: string): (types.Item?, error?)
    local cached = cache[item_id]
    if cached then return cached, nil end
    local item, err = M.get(db, board_id, item_id)
    if err or not item then return nil, err end
    cache[item_id] = item
    return item, nil
end

function M.children(db: storage.Executor, board_id: string, parent_id: string, limit: integer): ({ types.Item }?, error?)
    local rows, err = db:query("SELECT * FROM kickside_work_item WHERE board_id = $1 AND parent_id = $2 ORDER BY rank, item_id LIMIT $3",
        { board_id, parent_id, limit })
    if err then return nil, errors.wrap(err, "children read failed") end
    return item_rows(rows or {})
end

function M.count(db: storage.Executor, board_id: string): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1", { board_id })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.child_count(db: storage.Executor, board_id: string, parent_id: string): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND parent_id = $2",
        { board_id, parent_id })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.count_long_ranks(db: storage.Executor, board_id: string, limit: integer): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND life <> 'purged' AND length(rank) > $2",
        { board_id, limit })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.page_ids(db: storage.Executor, board_id: string, after: string, limit: integer): ({ types.Row }?, error?)
    return db:query("SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND item_id > $2 ORDER BY item_id LIMIT $3",
        { board_id, after, limit })
end

function M.page_live_ids(db: storage.Executor, board_id: string, after: string, limit: integer): ({ string }?, error?)
    local rows, err = db:query("SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND item_id > $2 AND life <> 'purged' ORDER BY item_id LIMIT $3",
        { board_id, after, limit })
    if err then return nil, err end
    local ids: { string } = {}
    for i, row in ipairs(rows or {}) do
        local id, decode_err = codec.need(row, "item_id")
        if decode_err or not id then return nil, decode_err end
        ids[i] = id
    end
    return ids, nil
end

function M.live_process_generations(db: storage.Executor, board_id: string): ({ types.Row }?, error?)
    return db:query("SELECT DISTINCT type,process_generation FROM kickside_work_item WHERE board_id=$1 AND life='live'", { board_id })
end

function M.adoption_cohorts(db: storage.Executor, board_id: string, item_type: string): ({ types.Row }?, error?)
    return db:query([[SELECT process_generation, life, state, COUNT(*) AS count
        FROM kickside_work_item WHERE board_id=$1 AND type=$2 AND life IN ('live','trashed')
        GROUP BY process_generation, life, state ORDER BY process_generation, life, state]], { board_id, item_type })
end

function M.changes(tx: storage.Executor, board_id: string, applied: integer, seq: integer, item_id: string, limit: integer): ({ types.Row }?, error?)
    return tx:query([[SELECT updated_seq, item_id FROM kickside_work_item WHERE board_id = $1 AND updated_seq <= $2
        AND (updated_seq, item_id) > ($3, $4) ORDER BY updated_seq, item_id LIMIT $5]],
        { board_id, applied, seq, item_id, limit })
end

local function working_paths(board_id: string, moves: { storage.PathMove }): (string, string, storage.SqlParams)
    local params: storage.SqlParams = { board_id }
    local clauses = { "p0 AS (SELECT item_id, path FROM kickside_work_item WHERE board_id = $1)" }
    local current = "p0"
    for i, move in ipairs(moves) do
        local at = #params
        params[at + 1], params[at + 2], params[at + 3] = move.previous .. "%", move.path, #move.previous + 1
        local name = "p" .. i
        clauses[#clauses + 1] = name .. " AS (SELECT item_id, CASE WHEN path LIKE $" .. (at + 1) .. " THEN $" .. (at + 2)
            .. " || substr(path, $" .. (at + 3) .. ") ELSE path END AS path FROM " .. current .. ")"
        current = name
    end
    return table.concat(clauses, ", "), current, params
end

function M.subtree_stats(db: storage.Executor, board_id: string, moves: { storage.PathMove }, path: string, depth: integer): (storage.SubtreeStats?, error?)
    local paths, current, params = working_paths(board_id, moves)
    params[#params + 1] = path .. "%"
    local rows, err = db:query("WITH " .. paths .. " SELECT COUNT(*) AS n, "
        .. "MAX(length(path) - length(replace(path, '/', '')) - 1) AS depth FROM " .. current .. " WHERE path LIKE $" .. #params, params)
    if err then return nil, err end
    local row = rows and rows[1]
    if not row then return nil, errors.new({ kind = errors.INTERNAL, message = "subtree count has no row", details = { code = "row_corrupt" } }) end
    local decoded_2, decode_err = codec.need_int(row, "n")
    if decode_err then return nil, decode_err end
    local decoded_2 = decoded_2 :: integer
    return { size = decoded_2, depth = codec.int(row.depth) or depth }, nil
end

function M.descendants(db: storage.Executor, board_id: string, moves: { storage.PathMove }, path: string, limit: integer, per: integer): ({ types.Item }?, error?)
    local paths, current, params = working_paths(board_id, moves)
    params[#params + 1] = path .. "%"
    params[#params + 1] = limit
    local rows, err = db:query("WITH " .. paths .. " SELECT item_id FROM " .. current .. " WHERE path LIKE $" .. (#params - 1)
        .. " ORDER BY path, item_id LIMIT $" .. #params, params)
    if err then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local decoded_1, decode_err = codec.need(row, "item_id")
        if decode_err then return nil, decode_err end
        local decoded_1 = decoded_1 :: string
        ids[#ids + 1] = decoded_1
    end
    return M.many(db, board_id, ids, per)
end

-- stale lists up to limit items that run an older definition of p and sit in a state the process declares or maps.
function M.stale(db: storage.Executor, board: types.Board, p: types.Process, limit: integer, dialect: string, per: integer): ({ types.Item }?, error?)
    local params: storage.SqlParams = { board.board_id, p.generation, p.id }
    local marks: { string } = {}
    for _, item_type in ipairs(board.compiled.item_types) do
        if item_type.process == p.id then
            params[#params + 1] = item_type.id
            marks[#marks + 1] = "$" .. #params
        end
    end
    if #marks == 0 then return {}, nil end
    params[#params + 1] = limit
    local definitions = dialect == "postgres"
        and "kickside_work_generation g CROSS JOIN LATERAL jsonb_array_elements(g.compiled::jsonb -> 'processes') p(value)"
        or "kickside_work_generation g, json_each(g.compiled, '$.processes') p"
    local process_id = dialect == "postgres" and "p.value ->> 'id'" or "json_extract(p.value, '$.id')"
    local migration = dialect == "postgres" and "p.value ->> 'migration'" or "json_extract(p.value, '$.migration')"
    local follows = "EXISTS (SELECT 1 FROM " .. definitions .. " WHERE g.board_id = i.board_id AND g.generation = i.process_generation AND "
        .. process_id .. " = $3 AND " .. migration .. " = 'follow')"
    local rows, err = db:query("SELECT i.item_id FROM kickside_work_item i WHERE i.board_id = $1 AND i.life <> 'purged' AND i.process_generation < $2 AND " .. follows
        .. " AND i.type IN (" .. table.concat(marks, ", ") .. ") ORDER BY i.item_id LIMIT $" .. #params, params)
    if err then return nil, errors.wrap(err, "stale item read failed") end
    local ids: { string } = {}
    for _, r in ipairs(rows or {}) do
        local decoded_1, decode_err = codec.need(r, "item_id")
        if decode_err then return nil, decode_err end
        local decoded_1 = decoded_1 :: string
        ids[#ids + 1] = decoded_1
    end
    return M.many(db, board.board_id, ids, per)
end

function M.changed_ids(db: storage.Executor, board_id: string, applied: integer, through: integer): ({ string }?, error?)
    local rows, err = db:query("SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND updated_seq > $2 AND updated_seq <= $3 ORDER BY item_id",
        { board_id, applied, through })
    if err then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, decode_err = codec.need(row, "item_id")
        if decode_err or not id then return nil, decode_err end
        ids[#ids + 1] = id
    end
    return ids, nil
end

function M.process_generations(db: storage.Executor, board_id: string, limit: integer): ({ integer }?, error?)
    local rows, err = db:query("SELECT DISTINCT process_generation FROM kickside_work_item WHERE board_id=$1 AND life<>'purged' LIMIT $2",
        { board_id, limit })
    if err then return nil, err end
    local out: { integer } = {}
    for i, row in ipairs(rows or {}) do
        local generation, decode_err = codec.need_int(row, "process_generation")
        if decode_err or not generation then return nil, decode_err end
        out[i] = generation
    end
    return out, nil
end

local ITEM_COLUMNS: { storage.Column } = {}
for _, name in ipairs({ "board_id", "item_id", "number", "type", "state", "category", "process_generation", "visit", "parent_id",
    "path", "rank", "version", "life", "life_at", "document", "created_seq", "updated_seq", "created_at", "updated_at", "process_data", "findings", "move_id", "purge_pending", "moved_out" }) do
    ITEM_COLUMNS[#ITEM_COLUMNS + 1] = { name = name }
end
local ITEM_UPSERT = [[ ON CONFLICT (board_id, item_id) DO UPDATE SET state = excluded.state, category = excluded.category,
    process_generation = excluded.process_generation, visit = excluded.visit, parent_id = excluded.parent_id, path = excluded.path,
    move_id = excluded.move_id, moved_out = excluded.moved_out, rank = excluded.rank, version = excluded.version, life = excluded.life, life_at = excluded.life_at,
    purge_pending = CASE WHEN excluded.life='purged' AND kickside_work_item.life<>'purged' THEN 1 ELSE kickside_work_item.purge_pending END,
    findings = excluded.findings, process_data = excluded.process_data, document = excluded.document, updated_seq = excluded.updated_seq, updated_at = excluded.updated_at]]

local function item_row(item: types.Item): storage.SqlParams
    return { item.board_id, item.item_id, item.number, item.type, item.state, item.category, item.process_generation, item.visit,
        item.parent_id or sql.NULL, item.path, item.rank or sql.NULL, item.version, item.life, item.life_at or sql.NULL,
        next(item.document) == nil and "{}" or json.encode(item.document), item.created_seq, item.updated_seq, item.created_at or "", item.updated_at or "", codec.encode(item.work or {}),
        codec.encode({ invariant = item.findings, formula = item.formula_findings }), item.move_id or sql.NULL, item.life == "purged" and 1 or 0, item.moved_out and 1 or 0 }
end

function M.upsert_many(tx: storage.Executor, items: { types.Item }, per: integer): (unknown?, error?)
    local rows: { storage.SqlParams } = {}
    for _, item in ipairs(items) do rows[#rows + 1] = item_row(item) end
    return bulk.insert(tx, "kickside_work_item", ITEM_COLUMNS, rows, per, ITEM_UPSERT)
end

function M.subtree_size(tx: storage.Executor, board_id: string, path: string): (integer?, error?)
    local rows, err = tx:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND path LIKE $2",
        { board_id, path .. "%" })
    if err then return nil, err end
    if not rows or not rows[1] then return nil, codec.corrupt("subtree count has no row") end
    return codec.need_int(rows[1], "n")
end

function M.deepest_path(tx: storage.Executor, board_id: string, path: string): (string?, error?)
    local rows, err = tx:query([[SELECT path FROM kickside_work_item WHERE board_id = $1 AND path LIKE $2
        ORDER BY length(path) DESC LIMIT 1]], { board_id, path .. "%" })
    if err then return nil, err end
    if rows and rows[1] then return codec.need(rows[1], "path") end
    return path, nil
end

function M.rewrite_paths(tx: storage.Executor, board_id: string, item_id: string, old_path: string, path: string, seq: integer, at: string): (integer?, error?)
    local affected, err = tx:execute([[UPDATE kickside_work_item SET path = $1 || substr(path, $2), updated_seq = $3, updated_at = $4
        WHERE board_id = $5 AND path LIKE $6 AND item_id <> $7]], { path, #old_path + 1, seq, at, board_id, old_path .. "%", item_id })
    if err then return nil, errors.wrap(err, "subtree move failed") end
    local rewritten = affected and math.tointeger(affected.rows_affected)
    if not rewritten then return nil, codec.corrupt("subtree update returned no row count") end
    return rewritten, nil
end

function M.last_rank(tx: storage.Executor, board_id: string, exclude: string?): (string?, error?)
    local rows, err = tx:query("SELECT rank FROM kickside_work_item WHERE board_id = $1 AND item_id <> $2 ORDER BY rank DESC LIMIT 1",
        { board_id, exclude or "" })
    return rows and rows[1] and codec.text(rows[1].rank), err
end

function M.adjacent_rank(tx: storage.Executor, board_id: string, anchor: string, above: boolean, exclude: string): (string?, error?)
    local statement = above and "SELECT MIN(rank) AS rank FROM kickside_work_item WHERE board_id = $1 AND rank > $2 AND item_id <> $3"
        or "SELECT MAX(rank) AS rank FROM kickside_work_item WHERE board_id = $1 AND rank < $2 AND item_id <> $3"
    local rows, err = tx:query(statement, { board_id, anchor, exclude })
    return rows and rows[1] and codec.text(rows[1].rank), err
end

function M.set_rank(tx: storage.Executor, board_id: string, item_id: string, key: string, seq: integer, at: string): (unknown?, error?)
    return tx:execute("UPDATE kickside_work_item SET rank = $1, updated_seq = $2, updated_at = $3 WHERE board_id = $4 AND item_id = $5",
        { key, seq, at, board_id, item_id })
end

function M.rank_page(tx: storage.Executor, board_id: string, limit: integer, offset: integer): ({ types.Row }?, error?)
    return tx:query("SELECT item_id, rank FROM kickside_work_item WHERE board_id = $1 ORDER BY rank, item_id LIMIT $2 OFFSET $3",
        { board_id, limit, offset })
end

function M.children_live(tx: storage.Executor, board_id: string, parent_id: string, limit: integer): ({ types.Row }?, error?)
    return tx:query([[SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND parent_id = $2 AND life = 'live'
        ORDER BY item_id LIMIT $3]], { board_id, parent_id, limit })
end

function M.id_range(tx: storage.Executor, board_id: string, after: string, through: string, limit: integer): ({ string }?, error?)
    local rows, err = tx:query([[SELECT item_id FROM kickside_work_item WHERE board_id = $1 AND item_id > $2 AND item_id <= $3
        AND life <> 'purged' ORDER BY item_id LIMIT $4]], { board_id, after, through, limit })
    if err then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows or {}) do
        local id, id_err = codec.need(row, "item_id")
        if id_err or not id then return nil, id_err end
        ids[#ids + 1] = id
    end
    return ids, nil
end

function M.expired_trash(ex: storage.Executor, board_id: string, before: string, limit: integer): ({ types.Row }?, error?)
    return ex:query([[SELECT item_id, version FROM kickside_work_item WHERE board_id = $1 AND life <> 'live' AND life = 'trashed'
        AND life_at < $2 ORDER BY life_at, item_id LIMIT $3]], { board_id, before, limit })
end

return M
