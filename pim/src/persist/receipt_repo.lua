-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Receipts share the catalog event window, including eventless writes.
local codec = require("codec")
local catalog_repo = require("catalog_repo")
local clock = require("clock")
local failure = require("failure")
local persist_types = require("persist_types")
local types = require("types")
local values = require("values")

local M = {}
type Receipt = types.Receipt
type Position = { catalog_seq: integer, as_of: integer }
type Stored = { receipt: Receipt, first_seq: integer }

function M.get(ex: persist_types.Executor, catalog_id: string, marker: string): (Stored?, error?)
    local rows, err = ex:query([[SELECT request_hash, result, first_seq, event_count, noop FROM kickside_pim_receipt
        WHERE catalog_id = $1 AND marker = $2 AND expires_at > $3]], { catalog_id, marker, clock.now() })
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, nil end
    local row, decode_err = codec.decode_row(rows[1], { request_hash = "text", result = "json", first_seq = "int", event_count = "int", noop = "int" })
    if decode_err or not row then return nil, decode_err end
    return { first_seq = row.first_seq :: integer, receipt = { request_hash = row.request_hash :: string,
        result = row.result :: types.JsonObject, event_count = row.event_count :: integer, noop = row.noop == 1 } }, nil
end

local function record(tx: persist_types.Executor, catalog_id: string, receipt: Receipt, seq: integer, at: string, days: integer): (boolean?, error?)
    if not receipt.marker then return true, nil end
    local expires_at, expiry_err = clock.after(at, days)
    if expiry_err or not expires_at then return nil, expiry_err end
    local _, err = tx:execute([[INSERT INTO kickside_pim_receipt (catalog_id, marker, request_hash, result, first_seq, event_count, noop, expires_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8) ON CONFLICT (catalog_id, marker) DO UPDATE SET
        request_hash = excluded.request_hash, result = excluded.result, first_seq = excluded.first_seq, event_count = excluded.event_count,
        noop = excluded.noop, expires_at = excluded.expires_at WHERE kickside_pim_receipt.expires_at <= $9 OR (
            kickside_pim_receipt.request_hash = excluded.request_hash AND kickside_pim_receipt.event_count = 0 AND kickside_pim_receipt.noop = 0)]],
        { catalog_id, receipt.marker, receipt.request_hash, values.canonical(receipt.result), seq, receipt.event_count,
            receipt.noop and 1 or 0, expires_at, at })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

local function absent(): error
    return errors.new({ kind = errors.NOT_FOUND, message = "catalog is absent or deleting", details = { code = "catalog_not_found" } })
end

-- The fold holds the catalog lock and writes the schema before its receipt.
function M.record(tx: persist_types.Executor, catalog_id: string, receipt: Receipt, seq: integer, at: string, days: integer): (boolean?, error?)
    local rows, err = tx:query([[SELECT catalog_id FROM kickside_pim_catalog WHERE catalog_id = $1
        AND NOT EXISTS (SELECT 1 FROM kickside_pim_cleanup WHERE catalog_id = $1)]], { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    if #(rows or {}) == 0 then return nil, absent() end
    return record(tx, catalog_id, receipt, seq, at, days)
end

-- A pending hash reservation is completed only by the fold or an eventless result.
local function reserve(tx: persist_types.Executor, catalog_id: string, marker: string, hashed: string, position: Position,
    at: string, days: integer, dialect: string, result: types.JsonObject?): (boolean?, error?)
    local catalog, err = catalog_repo.get(tx, catalog_id, dialect)
    if err then return nil, err end
    if not catalog then return nil, absent() end
    local deleting, delete_err = tx:query("SELECT catalog_id FROM kickside_pim_cleanup WHERE catalog_id = $1", { catalog_id })
    if delete_err then return nil, failure.coded(delete_err, "internal") end
    if #(deleting or {}) > 0 then return nil, absent() end
    local stored, read_err = M.get(tx, catalog_id, marker)
    if read_err then return nil, read_err end
    local prior = stored and stored.receipt
    if prior and prior.request_hash ~= hashed then
        return nil, errors.new({ kind = errors.CONFLICT, message = "idempotency key reused with a different request", details = { code = "idempotency_conflict" } })
    end
    if prior and (prior.noop or prior.event_count ~= 0) then return false, nil end
    if catalog.applied_seq ~= position.catalog_seq then return false, nil end
    if prior and not result then return true, nil end
    return record(tx, catalog_id, { marker = marker, request_hash = hashed, result = result or {}, event_count = 0,
        noop = result ~= nil }, position.as_of, at, days)
end

function M.reserve(tx: persist_types.Executor, catalog_id: string, marker: string, hashed: string, position: Position,
    at: string, days: integer, dialect: string): (boolean?, error?)
    return reserve(tx, catalog_id, marker, hashed, position, at, days, dialect, nil)
end

function M.noop(tx: persist_types.Executor, catalog_id: string, marker: string, hashed: string, result: types.JsonObject,
    position: Position, at: string, days: integer, dialect: string): (boolean?, error?)
    return reserve(tx, catalog_id, marker, hashed, position, at, days, dialect, result)
end

function M.expire_orphans(tx: persist_types.Executor, limit: integer): (integer?, error?)
    local now = clock.now()
    local rows, err = tx:query([[SELECT catalog_id, marker FROM kickside_pim_receipt WHERE expires_at < $1
        ORDER BY expires_at, catalog_id, marker LIMIT $2]], { now, limit })
    if err then return nil, failure.coded(err, "internal") end
    for _, row in ipairs(rows or {}) do
        local _, delete_err = tx:execute("DELETE FROM kickside_pim_receipt WHERE catalog_id = $1 AND marker = $2 AND expires_at < $3",
            { row.catalog_id, row.marker, now })
        if delete_err then return nil, failure.coded(delete_err, "internal") end
    end
    return #(rows or {}), nil
end

return M
