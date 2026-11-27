-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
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

local function stale_type_marks(params: storage.SqlParams, values: { string }): string
    local list: { string } = {}
    for _, v in ipairs(values) do
        params[#params + 1] = v
        list[#list + 1] = "$" .. #params
    end
    return table.concat(list, ", ")
end

local function process_types(board: types.Board, p: types.Process): { string }
    local out: { string } = {}
    for _, t in ipairs(board.compiled.item_types) do
        if t.process == p.id then out[#out + 1] = t.id end
    end
    return out
end

-- stale lists up to limit items that run an older definition of p and sit in a state the process declares or maps.
function M.stale(db: storage.Executor, board: types.Board, p: types.Process, limit: integer, dialect: string, per: integer): ({ types.Item }?, error?)
    local types_of = process_types(board, p)
    if #types_of == 0 then return {}, nil end
    local params: storage.SqlParams = { board.board_id, p.generation, p.id }
    local type_marks = stale_type_marks(params, types_of)
    params[#params + 1] = limit
    local definitions = dialect == "postgres"
        and "kickside_work_generation g CROSS JOIN LATERAL jsonb_array_elements(g.compiled::jsonb -> 'processes') p(value)"
        or "kickside_work_generation g, json_each(g.compiled, '$.processes') p"
    local process_id = dialect == "postgres" and "p.value ->> 'id'" or "json_extract(p.value, '$.id')"
    local migration = dialect == "postgres" and "p.value ->> 'migration'" or "json_extract(p.value, '$.migration')"
    local follows = "EXISTS (SELECT 1 FROM " .. definitions .. " WHERE g.board_id = i.board_id AND g.generation = i.process_generation AND "
        .. process_id .. " = $3 AND " .. migration .. " = 'follow')"
    local rows, err = db:query("SELECT i.item_id FROM kickside_work_item i WHERE i.board_id = $1 AND i.life <> 'purged' AND i.process_generation < $2 AND " .. follows
        .. " AND i.type IN (" .. type_marks .. ") ORDER BY i.item_id LIMIT $" .. #params, params)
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

return M
