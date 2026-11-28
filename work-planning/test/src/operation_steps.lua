-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local steps = require("steps")
type Status = steps.Map & { status: string }
local function finished(h: fixture.Handle, id: unknown): Status
    local status: Status?
    steps.wait_for(h.id, "bulk completion", function(): boolean
        local current = steps.call(h, "bulk_status", { bulk_id = id }) :: Status
        status = current
        return current.status == "done" or current.status == "failed" or current.status == "cancelled"
    end)
    return assert(status)
end
return { finished = finished }
