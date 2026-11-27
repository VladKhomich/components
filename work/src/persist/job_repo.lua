-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local sql = require("sql")
local codec = require("codec")
local domain = require("domain")
local M = {}

function M.pending(db: storage.Executor, board_id: string, recompute: boolean?): ({ domain.Row }?, error?)
    local kind = recompute and "job_type IN ('reindex', 'recompute')" or "job_type = 'reindex'"
    return db:query("SELECT 1 FROM kickside_work_job WHERE board_id = $1 AND " .. kind .. " AND status <> 'done' LIMIT 1", { board_id })
end

function M.demand(db: storage.Executor, board_id: string, kind: string): ({ domain.Row }?, error?)
    return db:query("SELECT key, status, job_id FROM kickside_work_job WHERE board_id = $1 AND job_type = $2", { board_id, kind })
end

function M.finish_rebuild(db: storage.Executor, board_id: string, job_id: string, kind: string, key: unknown): (boolean, error?)
    local rows, err = db:query("UPDATE kickside_work_job SET status = 'done', error = NULL, failed_at = NULL WHERE board_id = $1 AND job_id = $2 AND job_type = $3 AND key = $4 AND status <> 'done' RETURNING job_id", { board_id, job_id, kind, key })
    if err then return false, err end
    return rows ~= nil and rows[1] ~= nil, nil
end

function M.record(db: storage.Executor, board_id: string, job_id: string, status: string, message: string?, failed_at: string?): (unknown?, error?)
    return db:execute([[UPDATE kickside_work_job SET status = $1, error = $2, failed_at = $3 WHERE board_id = $4 AND job_id = $5
        AND (status <> $1 OR COALESCE(error, '') <> COALESCE($2, ''))]],
        { status, message or sql.NULL, failed_at or sql.NULL, board_id, job_id })
end

function M.demand_reindex(db: storage.Executor, board_id: string, job_id: string, key: string): (unknown?, error?)
    return db:execute([[INSERT INTO kickside_work_job (board_id, job_id, job_type, key, status, error)
        VALUES ($1, $2, 'reindex', $3, 'pending', NULL) ON CONFLICT (board_id, job_id) DO UPDATE SET
        key = excluded.key, status = 'pending', error = NULL]], { board_id, job_id, key })
end

function M.advance_reindex(db: storage.Executor, board_id: string, job_id: string, key: string): (unknown?, error?)
    return db:execute("UPDATE kickside_work_job SET key = $1 WHERE board_id = $2 AND job_id = $3", { key, board_id, job_id })
end

-- rebuilds reads the durable demand and failure state for query admission and public meta.
function M.rebuilds(db: storage.Executor, board_id: string): ({ domain.Row }?, error?)
    return db:query("SELECT job_type, key, status, error FROM kickside_work_job WHERE board_id = $1 AND job_type IN ('reindex', 'recompute') AND status <> 'done' ORDER BY job_type", { board_id })
end

-- Finds a failed migration awaiting a wake.
function M.parked_migration(db: storage.Executor, board_id: string): ({ job_id: string, error: string }?, error?)
    local rows, err = db:query("SELECT job_id, error FROM kickside_work_job WHERE board_id = $1 AND job_type = 'migration' AND status = 'failed' ORDER BY job_id LIMIT 1", { board_id })
    if err then return nil, errors.wrap(err, "migration job read failed") end
    local row: domain.Row? = rows and rows[1]
    if not row then return nil, nil end
    local job_id, decode_err = codec.need(row, "job_id")
    if decode_err or job_id == nil then return nil, decode_err end

    return { job_id = job_id, error = codec.text(row.error) or "" }, nil
end

return M
