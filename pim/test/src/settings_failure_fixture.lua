-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local store = require("store")
local faults = require("faults")

local M = {}

function M.arm(actor_id: string, mode: string)
    local cache = assert(store.get("app:settings_faults"))
    local _, err = cache:set(actor_id, mode, 30)
    cache:release()
    assert(not err, tostring(err))
end

function M.get_namespace(input)
    local actor = security.actor()
    local identity = actor and actor:meta().execution_identity
    if identity and input.namespace == "kickside.pim" then
        local modes = { pause_deferred_settings = true, refuse_deferred_settings = true }
        local deferred
        if not identity.component_id then
            deferred = faults.take("actor:" .. actor:id(), modes)
        elseif security.can("threads.output.publish", "kickside.pim.events:rebuild.completed") then
            deferred = faults.take(identity.component_id, modes)
        end
        if deferred and deferred.mode == "pause_deferred_settings" then faults.rendezvous(assert(deferred.request)) end
        if deferred and deferred.mode == "refuse_deferred_settings" then
            return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false, message = "fixture refuses deferred settings" })
        end
    end
    local mode
    if actor and input.namespace == "kickside.pim" then
        local cache = assert(store.get("app:settings_faults"))
        local err
        mode, err = cache:get(actor:id())
        if mode then
            local _, delete_err = cache:delete(actor:id())
            err = delete_err
        end
        cache:release()
        if err and err:kind() ~= errors.NOT_FOUND then return nil, err end
    end
    if mode == "unreadable" then return { success = false, error = "settings read fails" }, nil end
    if mode == "native" then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false, message = "fixture settings refused",
            details = { code = "settings_access_denied", marker = "kept" } })
    end
    local settings = assert(assert(contract.get("kickside.settings:settings")):open("kickside.settings:settings_binding"))
    local result, err = settings:get_namespace(input)
    if not err and result.success and mode == "bad_value" then result.values.audit_days = "many" end
    return result, err
end

return M
