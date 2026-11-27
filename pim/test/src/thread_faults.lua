-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local client = require("client")
local store = require("store")
local json = require("json")
local types = require("types")

local M = {}
type Fault = { mode: string, declaration: types.JsonObject?, request: types.JsonObject? }

function M.arm(id: string, mode: string, declaration: types.JsonObject?, request: types.JsonObject?)
    local cache = assert(store.get("app:thread_faults"))
    local _, err = cache:set(id, { mode = mode, declaration = declaration, request = request }, 60)
    cache:release()
    assert(not err, tostring(err))
end

local function take(id: string, modes: { [string]: boolean }): Fault?
    local cache = assert(store.get("app:thread_faults"))
    local fault, err = cache:get(id)
    if err or not fault or not modes[fault.mode] then
        cache:release()
        assert(not err or err:kind() == errors.NOT_FOUND, tostring(err))
        return nil
    end
    local _, delete_err = cache:delete(id)
    cache:release()
    assert(not delete_err, tostring(delete_err))
    return fault :: Fault
end

local function native(): types.ThreadsClient
    return assert(assert(contract.get("kickside.core:threads")):open("kickside.core:threads_binding")) :: types.ThreadsClient
end

local function change(id: string, declaration: types.JsonObject)
    local catalog = assert(client.open())
    assert(catalog:apply_schema({ catalog_id = id, declaration = declaration }))
end

function M.append(input)
    local fault = take(input.thread_id, { append = true, acknowledgement = true, conflict = true, revoke_on_append = true })
    if fault then
        if fault.mode == "append" then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture append refused" })
        end
        if fault.mode == "conflict" or fault.mode == "revoke_on_append" then
            if fault.declaration then change(input.thread_id, fault.declaration) end
            return nil, errors.new({ kind = errors.CONFLICT, message = "fixture head mismatch", details = { reason = "head_mismatch" } })
        end
    end
    local out, err = native():append_events(input)
    if not err and fault and fault.mode == "acknowledgement" then
        M.arm(input.thread_id, "catch_up")
    end
    return out, err
end

function M.ensure(input)
    if take(input.component_id, { ensure = true }) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture thread initialization refused" })
    end
    return native():ensure_thread(input)
end

function M.find(input)
    local fault = take(input.thread_id, { revoke_before_read = true, guarded_winner = true, feed_head = true })
    if fault then
        if fault.mode == "feed_head" then return fault.request, nil end
        if fault.request then
            local catalog = assert(client.open())
            local request = fault.request
            request.catalog_id = input.thread_id
            local winner = assert(catalog:apply(request))
            assert(winner.applied and winner.seq and not winner.replayed)
        end
        change(input.thread_id, assert(fault.declaration))
    end
    return native():find(input)
end

function M.catch_up(input)
    if take(input.thread_id, { catch_up = true }) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture catch-up refused" })
    end
    return native():catch_up_projection(input)
end

function M.cursor(input)
    local pair, err = native():get_projection_cursor(input)
    if not err and pair and input.kind == "app:state_fold" and input.projection_key
        and require("ctx").get("pim_test_mismatched_registration") == input.thread_id then
        local body = pair.projection.body
        if type(body) == "string" then body = assert(json.decode(body)) end
        body.worker_config.config = { marker = "other-registration" }
        pair.projection.body = json.encode(body)
    end
    return pair, err
end

function M.register(input)
    local out, err = native():register_projection(input)
    if out and not err and input.kind == "app:state_fold" then
        local fault = take(input.thread_id, { projection_registered = true })
        if fault then
            local reply = assert(fault.request)
            local sent, send_err = require("process").send(reply.pid, reply.topic, true)
            assert(sent, tostring(send_err))
        end
    end
    return out, err
end

function M.retire(input)
    local out, err = native():retire_subjects(input)
    if not err and take(input.thread_id, { retirement_reply = true }) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture loses retirement acknowledgement" })
    end
    return out, err
end

return M
