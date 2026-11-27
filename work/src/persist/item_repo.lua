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
    return codec.need_int(rows and rows[1] or {}, "n")
end

function M.child_count(db: storage.Executor, board_id: string, parent_id: string): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND parent_id = $2",
        { board_id, parent_id })
    if err then return nil, err end
    return codec.need_int(rows and rows[1] or {}, "n")
end

function M.count_long_ranks(db: storage.Executor, board_id: string, limit: integer): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND life <> 'purged' AND length(rank) > $2",
        { board_id, limit })
    if err then return nil, err end
    return codec.need_int(rows and rows[1] or {}, "n")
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

return M
