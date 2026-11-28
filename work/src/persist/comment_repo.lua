-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local domain = require("domain")
local codec = require("codec")
local storage_types = require("storage_types")

local M = {}

local function decode_comments(rows: { domain.Row }): ({ domain.CommentRow }?, error?)
    local out: { domain.CommentRow } = {}
    for _, row in ipairs(rows) do
        local comment, err = codec.comment(row)
        if err or not comment then return nil, err end
        out[#out + 1] = comment
    end
    return out, nil
end

function M.get(db: storage_types.Executor, board_id: string, comment_id: string): (domain.CommentRow?, error?)
    local rows, err = db:query("SELECT * FROM kickside_work_comment WHERE board_id = $1 AND comment_id = $2", { board_id, comment_id })
    if err then return nil, errors.wrap(err, "comment read failed") end
    local row = rows and rows[1]
    if not row then return nil, nil end
    return codec.comment(row)
end

-- comments lists an item's live comments, oldest first.
function M.list(db: storage_types.Executor, board_id: string, item_id: string, limit: integer, after: storage_types.CommentPosition?): ({ domain.CommentRow }?, error?)
    local params: storage_types.SqlParams = { board_id, item_id }
    local seek = ""
    if after then
        params[3], params[4] = after.created_at, after.comment_id
        seek = " AND (created_at, comment_id) > ($3, $4)"
    end
    params[#params + 1] = limit
    local rows, err = db:query("SELECT * FROM kickside_work_comment WHERE board_id = $1 AND item_id = $2 AND deleted = 0"
        .. seek .. " ORDER BY created_at, comment_id LIMIT $" .. #params, params)
    if err then return nil, errors.wrap(err, "comment read failed") end
    return decode_comments(rows or {})
end

function M.page(db: storage_types.Executor, board_id: string, item_id: string, after: string, limit: integer): ({ domain.CommentRow }?, error?)
    local rows, err = db:query([[SELECT * FROM kickside_work_comment WHERE board_id=$1 AND item_id=$2
        AND deleted=0 AND comment_id > $3 ORDER BY comment_id LIMIT $4]], { board_id,item_id,after,limit })
    if err then return nil, err end
    return decode_comments(rows or {})
end

function M.count_live(db: storage_types.Executor, board_id: string, item_id: string): (integer?, error?)
    local rows, err = db:query("SELECT COUNT(*) AS n FROM kickside_work_comment WHERE board_id=$1 AND item_id=$2 AND deleted=0", { board_id, item_id })
    if err then return nil, err end
    return codec.need_int(rows and rows[1], "n")
end

function M.add(tx: storage_types.Executor, board_id: string, id: string, item: string, body: string,
    mentions: string, author: string, at: string): (boolean, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_comment (board_id, comment_id, item_id, body, mentions, author, version, deleted, created_at, edited_at)
        VALUES ($1, $2, $3, $4, $5, $6, 1, 0, $7, NULL) ON CONFLICT (board_id, comment_id) DO NOTHING]],
        { board_id, id, item, body, mentions, author, at })
    return err == nil, err
end

function M.edit(tx: storage_types.Executor, board_id: string, id: string, body: string, mentions: string, at: string): (boolean, error?)
    local _, err = tx:execute([[UPDATE kickside_work_comment SET body = $1, mentions = $2, version = version + 1, edited_at = $3
        WHERE board_id = $4 AND comment_id = $5]], { body, mentions, at, board_id, id })
    return err == nil, err
end

function M.remove(tx: storage_types.Executor, board_id: string, id: string, at: string, seq: integer): (boolean, error?)
    local _, err = tx:execute([[UPDATE kickside_work_comment SET deleted = $4, body = '', mentions = '[]', version = version + 1, edited_at = $1
        WHERE board_id = $2 AND comment_id = $3]], { at, board_id, id, seq })
    return err == nil, err
end

-- Deleted rows carry the board sequence that fenced further writes.
function M.retirable_page(ex: storage_types.Executor, board_id: string, item_id: string?,
    boundary: integer?, limit: integer): ({ domain.Row }?, error?)
    if item_id then
        return ex:query([[SELECT comment_id FROM kickside_work_comment WHERE board_id=$1 AND item_id=$2
            ORDER BY comment_id LIMIT $3]], { board_id, item_id, limit })
    end
    return ex:query([[SELECT comment_id FROM kickside_work_comment WHERE board_id=$1 AND deleted>0 AND deleted<=$2
        ORDER BY deleted,comment_id LIMIT $3]], { board_id, boundary, limit })
end

function M.delete_ids(tx: storage_types.Executor, board_id: string, ids: { string }): (integer?, error?)
    local deleted = 0
    for _, id in ipairs(ids) do
        local result, err = tx:execute("DELETE FROM kickside_work_comment WHERE board_id=$1 AND comment_id=$2", { board_id, id })
        if err or not result then return nil, err end
        deleted = deleted + result.rows_affected
    end
    return deleted, nil
end

return M
