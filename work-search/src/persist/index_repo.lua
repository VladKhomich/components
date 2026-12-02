-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local json = require("json")
local index = require("index")
local text = require("text")
local types = require("types")

local M = {}

function M.load(db: db.Executor, attachment_id: string): (types.State?, error?)
    local rows, err = db:query("SELECT state FROM kickside_work_search_state WHERE attachment_id = $1", { attachment_id })
    if err or not rows or not rows[1] then return nil, err end
    local state, decode_err = json.decode(rows[1].state :: string)
    return state :: types.State?, decode_err
end

function M.delete_state(tx: db.Transaction, attachment_id: string): (boolean?, error?)
    local result, err = tx:execute("DELETE FROM kickside_work_search_state WHERE attachment_id=$1", { attachment_id })
    return result ~= nil, err
end

function M.attach(tx: db.Transaction, attachment: string, board: string): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_search_state (attachment_id, board_id, state)
        VALUES ($1,$2,'{}') ON CONFLICT (attachment_id) DO NOTHING]], { attachment, board })
    return not err or nil, err
end

function M.lock_state(tx: db.Transaction, attachment_id: string, board_id: string?): (types.State?, error?)
    local rows, err = tx:query([[UPDATE kickside_work_search_state SET board_id=board_id
        WHERE attachment_id=$1 RETURNING board_id, state]], { attachment_id })
    if err or not rows or not rows[1] then return nil, err end
    if board_id and rows[1].board_id ~= board_id then
        return nil, errors.new({ kind = errors.CONFLICT, message = "search attachment belongs to a different board",
            details = { code = "search_attachment_mismatch" } })
    end
    local state, decode_err = json.decode(rows[1].state :: string)
    return state :: types.State?, decode_err
end

function M.save(tx: db.Transaction, attachment_id: string, state: types.State): (boolean?, error?)
    state.revision = (state.revision or 0) + 1
    local encoded, err = json.encode(state)
    if err or not encoded then return nil, err end
    local result, save_err = tx:execute("UPDATE kickside_work_search_state SET state=$1 WHERE attachment_id=$2", { encoded, attachment_id })
    return result ~= nil, save_err
end

function M.candidates(tx: db.Transaction, sqlite: boolean, attachment_id: string, schema: integer, scope: string,
    query: string, limit: integer): ({ types.Candidate }?, error?)
    local state, err = M.load(tx, attachment_id)
    if err then return nil, err end
    local active = state and not state.deleting and state.active
    if not active or active.schema ~= schema or (active.scope ~= scope and active.scope ~= text.BOTH) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Work Search is building its index",
            details = { code = "search_indexing" } })
    end
    local key = text.key_query(query)
    if key then
        local rows, err = tx:query([[SELECT item_id, source_seq FROM kickside_work_search_row
            WHERE generation_id=$1 AND item_key=$2]], { active.id, key })
        return rows :: { types.Candidate }?, err
    end
    -- The text resolver covers lexical key matches in the shared index.
    if active.scope == text.BOTH and scope == text.KEY then return {}, nil end
    local match = index.lexical_query(query, sqlite)
    if not match then return {}, nil end
    local token = index.lexical_scope_token(active.id)
    if sqlite then
        local rows, err = tx:query([[WITH hits AS MATERIALIZED (
            SELECT rowid, rank FROM kickside_work_search_fts WHERE kickside_work_search_fts MATCH $1 LIMIT $2
        ) SELECT r.item_id, r.source_seq FROM hits JOIN kickside_work_search_row r ON r.row_id=hits.rowid
        WHERE r.generation_id=$3 ORDER BY hits.rank, hits.rowid]],
            { 'scope_token : "' .. token .. '" AND content : (' .. match .. ')', limit, active.id })
        return rows :: { types.Candidate }?, err
    end
    -- GiST streams a bounded match window before scoring its rows.
    local _, plan_err = tx:query([[SELECT set_config('enable_bitmapscan', 'off', true),
        set_config('enable_seqscan', 'off', true)]], {})
    if plan_err then return nil, plan_err end
    local rows, read_err = tx:query([[WITH hits AS MATERIALIZED (
        SELECT row_id, item_id, source_seq, search_vector FROM kickside_work_search_row
        WHERE search_vector @@ (to_tsquery('simple', $1) && to_tsquery('simple', $2)) LIMIT $3
    ) SELECT item_id, source_seq FROM hits ORDER BY ts_rank(search_vector, to_tsquery('simple', $1)) DESC, row_id]],
        { match, token .. "@scope.invalid:D", limit })
    return rows :: { types.Candidate }?, read_err
end

local function put(tx: db.Transaction, sqlite: boolean, generation: string, item: types.Document): error?
    local rows, err = tx:query([[INSERT INTO kickside_work_search_row (generation_id,item_id,item_key,source_seq,content)
        VALUES ($1,$2,$3,$4,$5) ON CONFLICT (generation_id,item_id) DO UPDATE
        SET item_key=excluded.item_key,source_seq=excluded.source_seq,content=excluded.content
        RETURNING row_id]], { generation, item.item_id, item.item_key, item.source_seq, item.content })
    if err or not sqlite then return err end
    local row_id = rows[1].row_id
    local _, delete_err = tx:execute("DELETE FROM kickside_work_search_fts WHERE rowid=$1", { row_id })
    if delete_err then return delete_err end
    local _, insert_err = tx:execute("INSERT INTO kickside_work_search_fts (rowid,content,scope_token) VALUES ($1,$2,$3)",
        { row_id, item.content, index.lexical_scope_token(generation) })
    return insert_err
end

-- The feed supplies distinct item ids in a page of at most 200 changes.
function M.put_page(tx: db.Transaction, sqlite: boolean, generation: string, items: { types.Document }): (boolean?, error?)
    if #items == 0 then return true, nil end
    local args: { unknown } = {}
    local tuples: { string } = {}
    local keys: { string } = {}
    for i, item in ipairs(items) do
        local n = #args
        args[n + 1], args[n + 2], args[n + 3], args[n + 4] = item.item_id, item.item_key, item.source_seq, item.content
        tuples[i] = string.format("(CAST($%d AS text), CAST($%d AS text), CAST($%d AS bigint), CAST($%d AS text))",
            n + 1, n + 2, n + 3, n + 4)
        keys[i] = "$" .. (n + 1)
    end
    args[#args + 1] = generation
    -- Restrict the target by key before the join can choose to scan the generation.
    local rows, err = tx:query("WITH incoming(change_id, item_key, source_seq, content) AS (VALUES " .. table.concat(tuples, ", ") .. [[)
        UPDATE kickside_work_search_row AS held SET source_seq=incoming.source_seq FROM incoming
        WHERE held.item_id=incoming.change_id AND held.item_key=incoming.item_key AND held.content=incoming.content
            AND held.generation_id=$]] .. #args .. " AND held.item_id IN (" .. table.concat(keys, ", ") .. ") RETURNING item_id", args)
    if err then return nil, err end
    local advanced: { [string]: boolean } = {}
    for _, row in ipairs(rows or {}) do advanced[row.item_id :: string] = true end
    for _, item in ipairs(items) do
        if not advanced[item.item_id] then
            local err = put(tx, sqlite, generation, item)
            if err then return nil, err end
        end
    end
    return true, nil
end

function M.remove(tx: db.Transaction, sqlite: boolean, generation: string, item_id: string): (boolean?, error?)
    local rows, err = tx:query("DELETE FROM kickside_work_search_row WHERE generation_id=$1 AND item_id=$2 RETURNING row_id", { generation, item_id })
    if err then return nil, err end
    if not sqlite or not rows or not rows[1] then return true, nil end
    local result, fts_err = tx:execute("DELETE FROM kickside_work_search_fts WHERE rowid=$1", { rows[1].row_id })
    return result ~= nil, fts_err
end

function M.drain(tx: db.Transaction, sqlite: boolean, generation: string): (boolean?, error?)
    local page = "(SELECT row_id FROM kickside_work_search_row WHERE generation_id=$1 ORDER BY item_id LIMIT $2)"
    local args = { generation, 200 }
    if sqlite then
        local _, err = tx:execute("DELETE FROM kickside_work_search_fts WHERE rowid IN " .. page, args)
        if err then return nil, err end
    end
    local removed, err = tx:execute("DELETE FROM kickside_work_search_row WHERE row_id IN " .. page, args)
    if err or not removed then return nil, err end
    return removed.rows_affected < 200, nil
end

return M
