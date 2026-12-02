-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local work_types = require("work_types")
local storage = require("storage")
local codec = require("codec")
local M = {}

M.TERMINAL = "status IN ('done', 'cancelled', 'failed')"
M.RETIRABLE = M.TERMINAL .. " AND NOT (kind = 'move' AND EXISTS (SELECT 1 FROM kickside_work_item i WHERE i.board_id = kickside_work_operation.board_id AND i.move_id = kickside_work_operation.operation_id))"

-- Phase receipts remain authoritative until their durable owner can retire.
M.PROTECTED_RECEIPT = "EXISTS (SELECT 1 FROM kickside_work_operation WHERE operation_id = CASE " ..
    "WHEN command_key LIKE 'move/%' THEN substr(command_key,6,36) WHEN command_key LIKE 'bulk/%' THEN substr(command_key,6,36) " ..
    "WHEN command_key LIKE 'apply/bulk/%' THEN substr(command_key,12,36) WHEN command_key LIKE 'schema/pack/%' THEN substr(command_key,13,36) " ..
    "WHEN command_key LIKE 'apply/pack/%' THEN substr(command_key,12,36) END AND NOT (" .. M.RETIRABLE .. ") AND (" ..
    "command_key LIKE ('move/' || operation_id || '/%') OR command_key LIKE ('bulk/' || operation_id || '/%') OR " ..
    "command_key LIKE ('apply/bulk/' || operation_id || '/%') OR command_key = ('schema/pack/' || operation_id) OR " ..
    "command_key LIKE ('apply/pack/' || operation_id || '/%')))"

function M.at(dialect: string): string
    local captured = dialect == "postgres" and "(actor_context::jsonb ->> 'captured_at')" or "json_extract(actor_context, '$.captured_at')"
    return "(substr(" .. captured .. ", 1, 19) || '.000000000Z')"
end

-- The age expression is an index key, but SQLite cannot seek it in a row
-- tuple. Equal-age and later-age seeks each inspect at most one candidate.
function M.selection(dialect: string, named: string, continuing: boolean): string
    local at=M.at(dialect)
    local head="SELECT *, " .. at .. " AS retention_at FROM kickside_work_operation WHERE board_id=$1 AND " .. M.TERMINAL .. " AND " .. at .. "<$2"
    local candidates=head .. named .. " ORDER BY " .. at .. ",operation_id LIMIT 1"
    if continuing then
        candidates="SELECT * FROM (SELECT * FROM (" .. head .. " AND " .. at .. "=$3 AND operation_id>$4 ORDER BY operation_id LIMIT 1) same_age UNION ALL SELECT * FROM (" .. head .. " AND " .. at .. ">$3 ORDER BY " .. at .. ",operation_id LIMIT 1) later_age) candidates ORDER BY retention_at,operation_id LIMIT 1"
    end
    return "SELECT kickside_work_operation.*, CASE WHEN " .. M.RETIRABLE .. " THEN 1 ELSE 0 END AS eligible FROM (" .. candidates .. ") kickside_work_operation"
end

function M.get(db: storage.Executor, dialect: string, board_id: string, id: string?, kind: string?, key: string?, before: string?): (work_types.OperationRow?, error?)
    local params: { unknown } = id and { board_id, id } or { board_id, kind, key }
    local age = ""
    if before then
        params[#params + 1] = before
        age = " AND NOT (" .. M.RETIRABLE .. " AND " .. M.at(dialect) .. " < $" .. #params .. ")"
    end
    local rows, err = db:query("SELECT * FROM kickside_work_operation WHERE board_id = $1 AND " .. (id and "operation_id = $2" or "kind = $2 AND key = $3") ..
        age, params)
    if err then return nil, err end
    if not rows or not rows[1] then return nil, nil end
    local row = rows[1]
    local data, derr = codec.stored(row.data, {} :: work_types.Row)
    if derr then return nil, derr end
    local counts, cerr = codec.stored(row.counts, {} :: { [string]: integer })
    if cerr then return nil, cerr end
    return { board_id = board_id, operation_id = row.operation_id :: string, kind = row.kind :: string,
        request_hash = row.request_hash :: string, actor_id = row.actor_id :: string, actor_context = row.actor_context :: string,
        data = data :: work_types.Row, counts = counts :: { [string]: integer }, processed = codec.int(row.processed) :: integer,
        status = row.status :: string, error_code = codec.text(row.error_code), job_id = row.job_id :: string }, nil
end

function M.insert(tx: storage.Executor, board_id: string, id: string, kind: string, key: string, hashed: string,
    actor_id: string, actor_context: string, data: work_types.Row): (boolean, error?)
    local rows, err = tx:query([[INSERT INTO kickside_work_operation
        (board_id,operation_id,kind,key,request_hash,actor_id,actor_context,data,status,job_id)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,'pending','') ON CONFLICT (board_id,kind,key) DO NOTHING RETURNING operation_id]],
        { board_id, id, kind, key, hashed, actor_id, actor_context, codec.encode(data) })
    return rows ~= nil and rows[1] ~= nil, err
end

function M.set_job(tx: storage.Executor, board_id: string, id: string, job_id: string): (unknown?, error?)
    return tx:execute("UPDATE kickside_work_operation SET job_id = $1 WHERE board_id = $2 AND operation_id = $3", { job_id, board_id, id })
end

function M.fail_prepare(db: storage.Executor, owner: work_types.OperationRow): (unknown?, error?)
    return db:execute([[UPDATE kickside_work_operation SET status = 'failed', error_code = 'head_mismatch', key = NULL
        WHERE board_id = $1 AND operation_id = $2 AND status = 'pending']], { owner.board_id, owner.operation_id })
end

function M.reopen(db: storage.Executor, owner: work_types.OperationRow): (unknown?, error?)
    return db:execute([[UPDATE kickside_work_operation SET status = 'pending', error_code = NULL
        WHERE board_id = $1 AND operation_id = $2 AND status = 'failed']], { owner.board_id, owner.operation_id })
end

function M.cancel(db: storage.Executor, board_id: string, id: string): (boolean, error?)
    local rows, err = db:query([[UPDATE kickside_work_operation SET status = 'cancelled'
        WHERE board_id = $1 AND operation_id = $2 AND status IN ('pending','running') RETURNING operation_id]], { board_id, id })
    return rows ~= nil and rows[1] ~= nil, err
end

function M.update(db: storage.Executor, owner: work_types.OperationRow, status: string, code: string?, save_data: boolean?): (string?, error?)
    local params: {unknown} = { status, owner.processed, codec.encode(owner.counts), code or sql.NULL }
    if save_data then params[5] = codec.encode(owner.data) end
    local board_param = save_data and 6 or 5
    params[board_param], params[board_param+1] = owner.board_id, owner.operation_id
    local updated, uerr = db:query([[UPDATE kickside_work_operation SET status = CASE WHEN status = 'cancelled' THEN status ELSE $1 END,
        processed = $2, counts = $3, error_code = $4]] .. (save_data and ", data = $5" or "") .. " WHERE board_id = $" .. board_param .. " AND operation_id = $" .. (board_param+1) .. " RETURNING status", params)
    if uerr then return nil, uerr end
    if not updated or not updated[1] then return nil, errors.new({ kind = errors.NOT_FOUND, message = "operation owner is absent", details = { code = "operation_not_found" } }) end
    return updated[1].status :: string, nil
end

function M.retirement_candidate(db: storage.Executor, dialect: string, board_id: string, before: string,
    kind: string?, key: string?, after: string?): (work_types.Row?, error?)
    local params: storage.SqlParams = { board_id, before }
    local named = ""
    local continuing = false
    if kind then
        named = " AND kind = $3 AND key = $4"
        params[3], params[4] = kind, key
    elseif after and after ~= "" then
        local anchor, err = codec.stored(after, {} :: storage.OperationPosition)
        if err or not anchor then return nil, err end
        params[3], params[4] = anchor.at, anchor.id
        continuing = true
    end
    local rows, err = db:query(M.selection(dialect, named, continuing), params)
    return rows and rows[1], err
end

function M.delete_retirable(db: storage.Executor, dialect: string, board_id: string, id: string, before: string): (boolean, error?)
    local rows, err = db:query("DELETE FROM kickside_work_operation WHERE board_id = $1 AND operation_id = $2 AND " ..
        M.RETIRABLE .. " AND " .. M.at(dialect) .. " < $3 RETURNING operation_id", { board_id, id, before })
    return rows ~= nil and rows[1] ~= nil, err
end

return M
