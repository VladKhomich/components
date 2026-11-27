-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local domain = require("domain")
local codec = require("codec")
local operations = require("operations")
local M = {}

function M.get(db: storage.Executor, board_id: string, key: string, principal: string, before: string?): ({ receipt: domain.Receipt, seq: integer }?, error?)
    local params: storage.SqlParams = { board_id, key }
    local age = ""
    if before then
        params[3] = before
        age = " AND (at >= $3 OR " .. operations.PROTECTED_RECEIPT .. ")"
    end
    local rows, rerr = db:query("SELECT request_hash, principal, result, seq FROM kickside_work_receipt WHERE board_id = $1 AND command_key = $2" .. age, params)
    if rerr then return nil, rerr end
    local row = rows and rows[1]
    if not row then return nil, nil end
    if row.principal ~= principal then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "command key belongs to another principal", details = { code = "idempotency_principal_mismatch" } })
    end
    local seq, seq_err = codec.need_int(row, "seq")
    if seq_err or not seq then return nil, seq_err end
    local result, result_err = codec.stored(row.result, {} :: domain.JsonObject)
    if result_err then return nil, result_err end
    local hashed, hash_err = codec.need(row, "request_hash")
    if hash_err or not hashed then return nil, hash_err end
    return { receipt = { request_hash = hashed, result = result :: domain.JsonObject }, seq = seq }, nil
end

function M.record(tx: storage.Executor, board_id: string, key: string, hashed: string, principal: string?,
    at: string?, result: domain.JsonObject, seq: integer): (unknown?, error?)
    return tx:execute("INSERT INTO kickside_work_receipt (board_id, command_key, request_hash, principal, at, result, seq) VALUES ($1, $2, $3, $4, $5, $6, $7) ON CONFLICT (board_id, command_key) DO UPDATE SET request_hash = excluded.request_hash, principal = excluded.principal, at = excluded.at, result = excluded.result, seq = excluded.seq",
        { board_id, key, hashed, principal, at, codec.encode(result), seq })
end

return M
