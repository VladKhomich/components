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

function M.take(id: string, modes: { [string]: boolean }): Fault?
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

function M.rendezvous(reply: types.JsonObject)
    local process = require("process")
    local resume = assert(process.listen(reply.topic))
    assert(process.send(reply.pid, reply.topic, tostring(process.pid())))
    local timeout = require("time").after("10s")
    local selected = require("channel").select({ resume:case_receive(), timeout:case_receive() })
    process.unlisten(resume)
    assert(selected.channel == resume, "test did not release the fixture call")
end

function M.append(input)
    local first = input.events[1]
    if first and first.type == "kickside.pim.events:product.checked" then
        local fault = M.take(input.thread_id .. ":" .. first.body.product_id, { stale_check = true })
        if fault then
            local catalog = assert(client.open())
            local request = assert(fault.request)
            request.catalog_id = input.thread_id
            local edit = assert(catalog:apply(request))
            assert(edit.outcomes[1].outcome == "updated", json.encode(edit))
        end
    end
    if first and first.type == "kickside.pim.events:product.purged" then
        local fault = M.take(input.thread_id, { restore_during_purge = true })
        if fault then
            M.rendezvous(assert(fault.request))
        end
    end
    local fault = M.take(input.thread_id, { append = true, acknowledgement = true, conflict = true,
        revoke_on_append = true, version_conflict = true,
        purge_refused = first and first.type == "kickside.pim.events:product.purged",
        release_failed = first and first.type == "kickside.pim.events:product.released",
        release_conflict = first and first.type == "kickside.pim.events:product.released",
    })
    if fault then
        if fault.mode == "purge_refused" or fault.mode == "release_failed" then
            return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false, message = "fixture refused " .. first.type })
        end
        if fault.mode == "append" then
            return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture append refused" })
        end
        if fault.mode == "version_conflict" then
            return nil, errors.new({ kind = errors.CONFLICT, retryable = false, message = "fixture subject version mismatch",
                details = { reason = "version_mismatch" } })
        end
        if fault.mode == "release_conflict" then
            return nil, errors.new({ kind = errors.CONFLICT, retryable = false, message = "fixture head mismatch",
                details = { reason = "head_mismatch" } })
        end
        if fault.mode == "conflict" or fault.mode == "revoke_on_append" then
            if fault.declaration then change(input.thread_id, fault.declaration) end
            return nil, errors.new({ kind = errors.CONFLICT, retryable = false, message = "fixture head mismatch",
                details = { reason = "head_mismatch" } })
        end
    end
    local threads = native()
    if first and first.type == "kickside.pim.events:model.release_requested"
        and M.take(input.thread_id, { pause_projection_on_release = true }) then
        assert(threads:pause_projection({ thread_id = input.thread_id, kind = "kickside.pim:catalog_model" }))
    end
    local out, err = threads:append_events(input)
    if not err and fault and fault.mode == "acknowledgement" then
        M.arm(input.thread_id, "catch_up")
    end
    return out, err
end

function M.prune_boundary(input)
    local result, err = native():prune_boundary(input)
    if err then return nil, err end
    local fault = M.take(input.thread_id, { prune_boundary = true })
    if fault then result.max_pruned_seq = assert(fault.request).max_pruned_seq end
    return result, nil
end

function M.retire(input)
    local result, err = native():retire_subjects(input)
    if not err and M.take(input.thread_id, { retirement_reply = true }) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "fixture lost the retirement response" })
    end
    return result, err
end

function M.ensure(input)
    if M.take(input.component_id, { ensure = true }) then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "fixture thread initialization refused" })
    end
    return native():ensure_thread(input)
end

function M.find(input)
    local fault = M.take(input.thread_id, { revoke_before_read = true, guarded_winner = true, feed_head = true })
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
    if M.take(input.thread_id, { catch_up = true }) then
        return { done = false }, nil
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
    if input.kind == "app:product_fold" then
        require("lifecycle_trace").record(input.thread_id, input.reset and "reset" or "register")
    end
    local out, err = native():register_projection(input)
    if out and not err and input.kind == "app:state_fold" then
        local fault = M.take(input.thread_id, { projection_registered = true })
        if fault then
            local reply = assert(fault.request)
            local sent, send_err = require("process").send(reply.pid, reply.topic, true)
            assert(sent, tostring(send_err))
        end
    end
    return out, err
end

return M
