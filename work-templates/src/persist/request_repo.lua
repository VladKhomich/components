-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local json = require("json")
local work = require("work")
local M = {}

function M.get(ex: db.Executor, board: string, actor: string, key: string): (work.ApplyRequest?, error?)
    local rows, err = ex:query([[SELECT request FROM kickside_work_templates_request
        WHERE board_id = $1 AND actor_id = $2 AND key = $3]], { board, actor, key })
    if err or not rows or not rows[1] then return nil, err end
    local request, decode_err = json.decode(rows[1].request :: string)
    return request :: work.ApplyRequest?, decode_err
end

function M.claim(ex: db.Executor, board: string, actor: string, key: string, request: string): (boolean?, error?)
    local result, err = ex:execute([[INSERT INTO kickside_work_templates_request (board_id, actor_id, key, request)
        VALUES ($1,$2,$3,$4) ON CONFLICT (board_id, actor_id, key) DO NOTHING]], { board, actor, key, request })
    return result and result.rows_affected == 1, err
end

function M.complete(ex: db.Executor, board: string, actor: string, key: string, seq: integer): (boolean, error?)
    local _, err = ex:execute([[UPDATE kickside_work_templates_request SET seq = $1
        WHERE board_id = $2 AND actor_id = $3 AND key = $4 AND seq IS NULL]], { seq, board, actor, key })
    return err == nil, err
end

function M.refused(ex: db.Executor, board: string, actor: string, key: string): (boolean, error?)
    local _, err = ex:execute([[DELETE FROM kickside_work_templates_request
        WHERE board_id = $1 AND actor_id = $2 AND key = $3 AND seq IS NULL]], { board, actor, key })
    return err == nil, err
end

function M.boards(ex: db.Executor, after: string, limit: integer): ({ string }?, error?)
    local ids: { string } = {}
    for _ = 1, limit do
        local rows, err = ex:query([[SELECT board_id FROM kickside_work_templates_request
            WHERE board_id > $1 ORDER BY board_id LIMIT 1]], { after })
        if err or not rows then return nil, err end
        if not rows[1] then break end
        after = rows[1].board_id :: string
        ids[#ids + 1] = after
    end
    return ids, nil
end

function M.retire(ex: db.Executor, board: string, boundary: integer?, limit: integer): (integer?, error?)
    local result, err
    if boundary then
        result, err = ex:execute([[DELETE FROM kickside_work_templates_request WHERE (board_id, actor_id, key) IN (
            SELECT board_id, actor_id, key FROM kickside_work_templates_request
            WHERE board_id = $1 AND seq <= $2 ORDER BY seq, actor_id, key LIMIT $3)]], { board, boundary, limit })
    else
        result, err = ex:execute([[DELETE FROM kickside_work_templates_request WHERE (board_id, actor_id, key) IN (
            SELECT board_id, actor_id, key FROM kickside_work_templates_request
            WHERE board_id = $1 ORDER BY actor_id, key LIMIT $2)]], { board, limit })
    end
    return result and result.rows_affected, err
end

return M
