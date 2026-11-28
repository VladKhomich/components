-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local sql = require("sql")
local time = require("time")

local function resolve(input)
    if input.deferred_owner == "kickside.work.jobs:bulk" then
        local db = assert(sql.get("app:db"))
        local waiting = assert(db:query([[UPDATE work_deferred_gate SET arrived = 1
            WHERE principal_id = $1 AND released = 0 RETURNING board_id]], { input.principal.id }))
        db:release()
        if waiting[1] then
            for _ = 1, 1200 do
                db = assert(sql.get("app:db"))
                local rows = assert(db:query("SELECT released FROM work_deferred_gate WHERE board_id = $1", { waiting[1].board_id }))
                db:release()
                if tonumber(rows[1].released) == 1 then break end
                time.sleep("50ms")
            end
        end
    end
    local client = assert(assert(contract.get("kickside.contract:scope_resolver")):open("app:real_scope_resolver"))
    return client:resolve(input)
end

return { resolve = resolve }
