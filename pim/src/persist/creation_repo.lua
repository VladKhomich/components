-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local codec = require("codec")
local failure = require("failure")
local persist_types = require("persist_types")
local values = require("values")

local M = {}
type Reservation = { component_id: string, token: string }

function M.proves(ex: persist_types.Executor, catalog_id: string, component_id: string, request: unknown, token: unknown): (boolean?, error?)
    local rows, err = ex:query("SELECT request, token FROM kickside_pim_creation WHERE catalog_id = $1 AND component_id = $2",
        { catalog_id, component_id })
    if err then return nil, failure.coded(err, "internal") end
    local row = rows and rows[1]
    return row ~= nil and row.request == values.canonical(request) and type(token) == "string" and row.token == token, nil
end

function M.prepare(tx: persist_types.Executor, catalog_id: string, component_id: string, request: unknown, token: string): (string?, error?)
    local encoded = values.canonical(request)
    local _, err = tx:execute([[INSERT INTO kickside_pim_creation (catalog_id, component_id, request, token, reserved_at)
        VALUES ($1, $2, $3, $4, $5) ON CONFLICT (component_id) DO UPDATE SET reserved_at = excluded.reserved_at
        WHERE kickside_pim_creation.reserved_at IS NOT NULL]], { catalog_id, component_id, encoded, token, clock.now() })
    if err then return nil, failure.coded(err, "internal") end
    local rows, read_err = tx:query("SELECT catalog_id, request, token FROM kickside_pim_creation WHERE component_id = $1", { component_id })
    if read_err then return nil, failure.coded(read_err, "internal") end
    local row = rows and rows[1]
    if not row or row.catalog_id ~= catalog_id or row.request ~= encoded then
        return nil, errors.new({ kind = errors.CONFLICT, message = "creation request differs", details = { code = "idempotency_conflict" } })
    end
    return codec.need(row, "token")
end

function M.confirm(tx: persist_types.Executor, component_id: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_creation SET reserved_at = NULL WHERE component_id = $1 AND reserved_at IS NOT NULL", { component_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.forget(tx: persist_types.Executor, component_id: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_pim_creation WHERE component_id = $1", { component_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.stale(ex: persist_types.Executor, before: string, limit: integer): ({ Reservation }?, error?)
    local rows, err = ex:query([[SELECT component_id, token FROM kickside_pim_creation WHERE reserved_at IS NOT NULL AND reserved_at < $1
        ORDER BY reserved_at, component_id LIMIT $2]], { before, limit })
    if err then return nil, failure.coded(err, "internal") end
    local out: { Reservation } = {}
    for _, row in ipairs(rows or {}) do
        local reservation, decode_err = codec.decode_row(row, { component_id = "text", token = "text" })
        if decode_err or not reservation then return nil, decode_err end
        out[#out + 1] = { component_id = reservation.component_id :: string, token = reservation.token :: string }
    end
    return out, nil
end

-- The guarded write rechecks the reservation after acquiring the row lock.
function M.expire(tx: persist_types.Executor, row: Reservation, present: boolean, before: string): (boolean?, error?)
    local statement = present and "UPDATE kickside_pim_creation SET reserved_at = NULL" or "DELETE FROM kickside_pim_creation"
    local result, err = tx:execute(statement .. " WHERE component_id = $1 AND token = $2 AND reserved_at < $3",
        { row.component_id, row.token, before })
    if err then return nil, failure.coded(err, "internal") end
    local affected = tonumber(result and result.rows_affected)
    if not affected then return nil, failure.corrupt("creation expiry reported no row count") end
    return not present and affected > 0, nil
end

return M
