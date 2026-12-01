-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")
local store = require("store")
local M = {}

function M.arm(actor_id: string, mode: string)
    local faults = assert(store.get("app:settings_faults"))
    local _, err = faults:set(actor_id, mode, 30)
    faults:release()
    assert(not err, tostring(err))
end

function M.get_namespace(input)
    local actor = security.actor()
    local mode
    if actor and input.namespace == "kickside.pim" then
        local faults = assert(store.get("app:settings_faults"))
        local err
        mode, err = faults:get(actor:id())
        if mode then
            local _, delete_err = faults:delete(actor:id())
            err = delete_err
        end
        faults:release()
        if err and err:kind() ~= errors.NOT_FOUND then return nil, err end
    end
    if mode == "unavailable" then return { success = false, error = "settings unavailable" }, nil end
    local native = assert(assert(contract.get("kickside.settings:settings")):open("kickside.settings:settings_binding"))
    local result, err = native:get_namespace(input)
    if not err and result.success and mode == "hidden" then
        local probe = assert(native:get_namespace({ namespace = "app.pim_admin_fixture" }))
        assert(probe.success, tostring(probe.error))
        result.values.audit_days = probe.values.audit_days
    end
    return result, err
end

return M
