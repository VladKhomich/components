-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local sql = require("sql")
local jobs = require("jobs")
local codec = require("codec")
local domain = require("domain")
local M = {}

function M.pending(db: storage.Executor, board_id: string): (boolean, error?)
    local rows, err = db:query("SELECT 1 FROM kickside_work_job WHERE board_id = $1 AND job_type = 'reindex' AND status <> 'done' LIMIT 1", { board_id })
    return rows ~= nil and rows[1] ~= nil, err
end

function M.state(db: storage.Executor, board_id: string, kind: string, pending_only: boolean?): ({ domain.Row }?, error?)
    local suffix = pending_only and " AND status <> 'done'" or ""
    return db:query("SELECT key, status, job_id FROM kickside_work_job WHERE board_id = $1 AND job_type = $2" .. suffix, { board_id, kind })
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

function M.demand(tx: sql.Transaction, dialect: string, board_id: string, kind: string, job_type: string,
    key: string, trace: domain.TraceContext?, deferred: boolean?): (string?, error?)
    local job, err = jobs.enqueue_tx(tx, dialect, { namespace = "kickside.work", scope = kind, key = board_id,
        owner_locator = { kind = "component", id = board_id }, slot = true, parked = deferred, demand = not deferred, job_type = job_type,
        trace_context = trace, immutable_payload = { board_id = board_id } })
    if err then return nil, err end
    local id = job and codec.text(job.id)
    if not id then return nil, codec.corrupt(kind .. " enqueue returned no job id") end
    local _, write_err = tx:execute([[INSERT INTO kickside_work_job (board_id, job_id, job_type, key, status, error)
        VALUES ($1, $2, $3, $4, 'pending', NULL) ON CONFLICT (board_id, job_id) DO UPDATE SET
        key = CASE WHEN excluded.job_type IN ('reindex', 'recompute') OR
            (excluded.job_type = 'rebalance' AND kickside_work_job.status = 'done') THEN excluded.key ELSE kickside_work_job.key END,
        status = CASE WHEN excluded.job_type = 'rebalance' AND kickside_work_job.status <> 'done' THEN kickside_work_job.status ELSE 'pending' END,
        error = NULL]], { board_id, id, kind, key })
    if write_err then return nil, write_err end
    return id, nil
end

function M.set_key(tx: storage.Executor, board_id: string, kind: string, key: string): (unknown?, error?)
    return tx:execute("UPDATE kickside_work_job SET key = $1 WHERE board_id = $2 AND job_type = $3", { key, board_id, kind })
end

function M.advance_reindex(db: storage.Executor, board_id: string, job_id: string, key: string): (unknown?, error?)
    return db:execute("UPDATE kickside_work_job SET key = $1 WHERE board_id = $2 AND job_id = $3", { key, board_id, job_id })
end

-- rebuilds reads the durable demand and failure state for query admission and public meta.
function M.rebuilds(db: storage.Executor, board_id: string): ({ domain.Row }?, error?)
    return db:query("SELECT job_type, key, status, error FROM kickside_work_job WHERE board_id = $1 AND job_type IN ('reindex', 'recompute') AND status <> 'done' ORDER BY job_type", { board_id })
end

function M.migration_status(db: storage.Executor, board_id: string): (string?, error?)
    local rows, err = db:query([[SELECT status FROM kickside_work_job WHERE board_id = $1
        AND job_type = 'migration' AND status IN ('pending', 'running', 'failed') LIMIT 1]], { board_id })
    if err then return nil, errors.wrap(err, "migration status read failed") end
    if rows and rows[1] then return codec.need(rows[1], "status") end
    return nil, nil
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
