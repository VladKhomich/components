-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local sql = require("sql")
local gates = require("gates")

local function resolve(input)
    if input.deferred_owner ~= nil and input.execution_root == nil then
        local db = assert(sql.get("app:db"))
        local waiting = assert(db:query([[UPDATE work_deferred_gate SET arrived = 1
            WHERE principal_id = $1 AND released = 0 AND mode = 'execution' RETURNING board_id]], { input.principal.id }))
        db:release()
        if waiting[1] then
            gates.arrived()
            local released, err = gates.wait_for_release(waiting[1].board_id, "work_deferred_gate")
            if err then return nil, err end
            if not released then
                return nil, errors.new({ kind = errors.TIMEOUT, message = "deferred fixture waits for its test release" })
            end
        end
    end
    local client = assert(assert(contract.get("kickside.contract:scope_resolver")):open("app:real_scope_resolver"))
    return client:resolve(input)
end

return { resolve = resolve }
