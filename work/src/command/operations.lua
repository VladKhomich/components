-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local work_types = require("work_types")
local storage = require("storage")
local uuid = require("uuid")
local jobs = require("jobs")
local identity = require("identity")
local database = require("database")
local repository = require("repository")
local policy = require("policy")
local board_repo = require("board_repo")
local defaults = require("defaults")
local clock = require("clock")
local writer = require("writer")
local M = {}

local function audit_cutoff(db: storage.Executor, board_id: string, base: work_types.Policy,
    now: work_types.Deadline): (string?, error?)
    local board, err = board_repo.get(db, board_id)
    if err then return nil, err end
    local effective, policy_err = policy.effective(base :: work_types.JsonObject, board and board.compiled.policy_overrides)
    if policy_err or not effective then return nil, policy_err end
    return clock.shift(now, -(effective.audit_days :: integer) * 86400000)
end

function M.get(board_id: string, id: string?, kind: string?, key: string?): (work_types.OperationRow?, error?)
    local base, err = defaults.read()
    if err or not base then return nil, err end
    local now = clock.deadline(0, time.now())
    return database.with_db(function(db: storage.Database, dialect: string): (work_types.OperationRow?, error?)
        local before, cutoff_err = audit_cutoff(db, board_id, base, now)
        if cutoff_err or not before then return nil, cutoff_err end
        return repository.get(db, dialect, board_id, id, kind, key, before)
    end)
end

function M.owner(request: work_types.OperationLocator, kind: string): (work_types.OperationRow?, error?)
    local err = writer.require_access(request.board_id, kind == "pack" and writer.admin_access() or writer.write_access())
    if err then return nil, err end
    local owner, oerr = M.get(request.board_id, request.operation_id or request.bulk_id or request.move_id, nil, nil)
    if oerr then return nil, oerr end
    if not owner or owner.kind ~= kind then return nil, errors.new({ kind = errors.NOT_FOUND, message = "operation is absent", details = { code = "operation_not_found" } }) end
    local aerr = writer.owner_access(owner.board_id, owner.actor_id)
    if aerr then return nil, aerr end
    return owner, nil
end

-- The owner and leased job commit together.
function M.create(board_id: string, kind: string, key: string, hashed: string, data: work_types.Row, parked: boolean?): (work_types.OperationRow?, error?)
    local captured, ierr = identity.capture()
    if ierr then return nil, ierr :: error end
    local encoded, eerr = identity.to_row(captured)
    if eerr or not encoded then return nil, eerr :: error? end
    local id = uuid.v4()
    local inserted, err = database.with_tx(function(tx: storage.Transaction, dialect: string): (boolean?, error?)
        local created, insert_err = repository.insert(tx, board_id, id, kind, key, hashed,
            encoded.actor_id :: string, encoded.actor_context :: string, data)
        if insert_err or not created then return created, insert_err end
        local job, job_err = jobs.enqueue_tx(tx, dialect, { namespace = "kickside.work", scope = board_id, key = kind .. ":" .. id,
            owner_locator = { kind = "component", id = board_id }, job_type = "kickside.work.jobs:" .. kind,
            immutable_payload = { board_id = board_id, operation_id = id }, slot = true, parked = parked, wake_key = "work:" .. id })
        if job_err then return nil, job_err end
        local _, link_err = repository.set_job(tx, board_id, id, job.id :: string)
        return true, link_err
    end)
    if err then return nil, err end
    local owner, oerr = M.get(board_id, inserted and id or nil, kind, key)
    if oerr then return nil, oerr end
    if not owner then
        if not inserted then
            return nil, errors.new({ kind = errors.CONFLICT, message = "operation key is unavailable until retention releases it",
                details = { code = "idempotency_conflict" } })
        end
        return nil, errors.new({ kind = errors.CONFLICT, message = "operation key was released during admission", details = { code = "operation_key_released" } })
    end
    if owner.request_hash ~= hashed then return nil, errors.new({ kind = errors.CONFLICT, message = "operation key names another request", details = { code = "idempotency_conflict" } }) end
    if not parked then
        local _, wake_err = jobs.wake_job(owner.job_id, { control = true, ensure_due = true })
        if wake_err then return nil, wake_err end
    end
    return owner, nil
end

function M.reject_move_prepare(owner: work_types.OperationRow): error?
    -- Settle the parked job before making the key reusable.
    local _, cancel_err = jobs.cancel(owner.job_id)
    if cancel_err then return cancel_err end
    local _, err = database.with_db(function(db) return repository.fail_prepare(db, owner) end)
    return err
end

function M.update(owner: work_types.OperationRow, status: string, code: string?, save_data: boolean?): error?
    local current, err = database.with_db(function(db) return repository.update(db, owner, status, code, save_data) end)
    if current then owner.status = current end
    return err
end

function M.resume(owner: work_types.OperationRow): (work_types.OperationRow?, error?)
    if owner.status ~= "failed" then return owner, nil end
    local _, err = database.with_db(function(db) return repository.reopen(db, owner) end)
    if err then return nil, err end
    local current, rerr = M.get(owner.board_id, owner.operation_id, nil, nil)
    if rerr or not current then return nil, rerr end
    if current.status == "pending" then
        local _, werr = jobs.wake_job(current.job_id, { control = true, ensure_due = true })
        if werr then return nil, werr end
    end
    return current, nil
end

return M
