-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Writer checks the caller and board access.
local security = require("security")
local component = require("component")
local clock = require("clock")
local failure = require("failure")
local error_envelope = require("error_envelope")
local read_threads = require("read_threads")
local threads = require("threads")
local receipts = require("receipts")
local domain = require("domain")
local limits = require("limits")
local seams = require("seams")

local M = {}

-- stamp_now is the command time in canonical UTC precision.
function M.stamp_now(): string
    return clock.now()
end

-- Commands carry WRITE; read surfaces check READ independently.
function M.write_access(): integer
    return component.ACCESS.WRITE :: integer
end

function M.admin_access(): integer
    return component.ACCESS.ADMIN :: integer
end

function M.require_access(board_id: string, access: integer): error?
    if not security.actor() then return errors.new({ details = { code = "authentication_required" }, kind = errors.PERMISSION_DENIED, message = "an authenticated actor is required" }) end
    if board_id == "" then return failure.invalid("board_id required") end
    local _, err = component.validate_access(board_id, access)
    if err then
        local received = err :: error
        local details = received:details() or {}
        if received:kind() == errors.PERMISSION_DENIED and details.code == nil then
            return error_envelope.wrap(received, "board access denied", { code = "board_access_denied", board_id = board_id, access = access })
        end
        return errors.wrap(received, "board access denied")
    end
    return nil
end

-- actor_id names the caller; require_access has already refused calls without one.
function M.actor_id(): string
    return (security.actor() :: security.Actor):id()
end

function M.owner_access(board_id: string, actor_id: string): error?
    if M.actor_id() == actor_id then return nil end
    return M.require_access(board_id, M.admin_access())
end

function M.invariants(board: domain.Board, item: domain.Item, ids: { string }): { domain.Finding }
    local allowed, findings, err = seams.guard(board, item, nil, ids)
    if err then return { { code = "guard_unavailable", message = err:message() } } end
    return not allowed and findings or {}
end

-- A keyed phase carries a receipt. Snapshot checks fence their own head.
function M.system(board_id: string, key: string?, writes: { domain.Write }, result: domain.JsonObject, boundary: domain.Deadline?): (domain.JsonObject?, error?)
    local until_at, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not until_at then return nil, deadline_err end
    if boundary and boundary.ns < until_at.ns then until_at = boundary end
    if key then
        local head, cerr = receipts.covered(board_id, until_at)
        if cerr then return nil, cerr end
        local hit, herr = receipts.command(board_id, key)
        if herr then return nil, herr end
        if hit then return hit.receipt.result, nil end
        local claim = receipts.claim(board_id, key, receipts.request_hash(result), result, head :: integer)
        table.insert(writes, 1, claim)
    end
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            receipts.decorate(event, M.actor_id(), M.stamp_now(), "work", nil, event.trace_context)
        end
    end
    local c, err = read_threads.open()
    if err or not c then return nil, err end
    local seq, aerr = threads.append(c, board_id, writes)
    if aerr then
        if not key then return nil, aerr end
        local _, uerr = receipts.covered(board_id, until_at)
        if uerr then return nil, uerr end
        local replayed, rerr = receipts.command(board_id, key)
        if rerr then return nil, rerr end
        if replayed then return replayed.receipt.result, nil end
        return nil, aerr
    end
    local _, uerr = receipts.covered(board_id, until_at, seq)
    if uerr then return nil, uerr end
    return result, nil
end

function M.progress(board_id: string, id: string, kind: string, processed: integer, total: integer, status: string, counts: { [string]: integer }, boundary: domain.Deadline?): error?
    local event: domain.Event = { type = "kickside.work.events:" .. kind .. ".progress", subject = kind .. ":" .. id,
        body = { operation_id = id, processed = processed, total = total, status = status, counts = counts } }
    local _, err = M.system(board_id, kind .. "/" .. id .. "/" .. status .. "/" .. processed,
        { { group = kind, events = { event }, ops = {}, caller_expect = false } }, {}, boundary)
    return err
end

return M
