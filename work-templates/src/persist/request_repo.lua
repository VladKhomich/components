-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local json = require("json")
local work = require("work")
local M = {}
local CLAIM_LEASE_MS = 60 * 1000
type Stored = { request: work.ApplyRequest, encoded: string, released: boolean }

function M.get(ex: db.Executor, board: string, actor: string, key: string): (Stored?, error?)
    local rows, err = ex:query([[SELECT request, CASE WHEN seq IS NULL AND claimed_at IS NULL THEN 1 ELSE 0 END AS released
        FROM kickside_work_templates_request
        WHERE board_id = $1 AND actor_id = $2 AND key = $3]], { board, actor, key })
    if err or not rows or not rows[1] then return nil, err end
    local row = rows[1]
    local encoded = row.request :: string
    local request, decode_err = json.decode(encoded)
    if decode_err then return nil, decode_err end
    return { request = request :: work.ApplyRequest, encoded = encoded, released = row.released == 1 }, nil
end

function M.claim(ex: db.Executor, board: string, actor: string, key: string, request: string, now: integer): (boolean?, error?)
    local result, err = ex:execute([[INSERT INTO kickside_work_templates_request (board_id, actor_id, key, request, claimed_at)
        VALUES ($1,$2,$3,$4,$5) ON CONFLICT (board_id, actor_id, key) DO UPDATE SET claimed_at = excluded.claimed_at
        WHERE kickside_work_templates_request.seq IS NULL AND kickside_work_templates_request.claimed_at IS NULL
        AND kickside_work_templates_request.request = excluded.request]], { board, actor, key, request, now })
    return result and result.rows_affected == 1, err
end

function M.complete(ex: db.Executor, board: string, actor: string, key: string, seq: integer): (boolean, error?)
    local _, err = ex:execute([[UPDATE kickside_work_templates_request SET seq = $1
        WHERE board_id = $2 AND actor_id = $3 AND key = $4 AND seq IS NULL]], { seq, board, actor, key })
    return err == nil, err
end

function M.release(ex: db.Executor, board: string, actor: string, key: string, claimed_at: integer): (boolean, error?)
    local _, err = ex:execute([[UPDATE kickside_work_templates_request SET claimed_at = NULL
        WHERE board_id = $1 AND actor_id = $2 AND key = $3 AND seq IS NULL AND claimed_at = $4]], { board, actor, key, claimed_at })
    return err == nil, err
end

function M.refused(ex: db.Executor, board: string, actor: string, key: string, claimed_at: integer): (boolean, error?)
    local _, err = ex:execute([[DELETE FROM kickside_work_templates_request
        WHERE board_id = $1 AND actor_id = $2 AND key = $3 AND seq IS NULL AND claimed_at = $4]], { board, actor, key, claimed_at })
    return err == nil, err
end

function M.boards(ex: db.Executor, after: string, limit: integer): ({ string }?, error?)
    local rows, err = ex:query([[WITH RECURSIVE boards(board_id, n) AS (
        SELECT (SELECT board_id FROM kickside_work_templates_request
            WHERE board_id > $1 ORDER BY board_id LIMIT 1), 1 WHERE $2 > 0
        UNION ALL
        SELECT (SELECT board_id FROM kickside_work_templates_request
            WHERE board_id > boards.board_id ORDER BY board_id LIMIT 1), n + 1
        FROM boards WHERE board_id IS NOT NULL AND n < $2
    ) SELECT board_id FROM boards WHERE board_id IS NOT NULL ORDER BY board_id]], { after, limit })
    if err or not rows then return nil, err end
    local ids: { string } = {}
    for _, row in ipairs(rows) do ids[#ids + 1] = row.board_id :: string end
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

function M.retire_claims(ex: db.Executor, now: integer, limit: integer): (integer?, error?)
    local result, err = ex:execute([[DELETE FROM kickside_work_templates_request
        WHERE seq IS NULL AND claimed_at <= $1 AND (board_id, actor_id, key) IN (
            SELECT board_id, actor_id, key FROM kickside_work_templates_request
            WHERE seq IS NULL AND claimed_at <= $1 ORDER BY claimed_at, board_id, actor_id, key LIMIT $2)]],
        { now - CLAIM_LEASE_MS, limit })
    return result and result.rows_affected, err
end

function M.next_claim_deadline(ex: db.Executor): (integer?, error?)
    local rows, err = ex:query([[SELECT claimed_at FROM kickside_work_templates_request
        WHERE seq IS NULL AND claimed_at IS NOT NULL ORDER BY claimed_at LIMIT 1]])
    return rows and rows[1] and (rows[1].claimed_at :: integer) + CLAIM_LEASE_MS, err
end

return M
