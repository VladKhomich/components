-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local jobs = require("jobs")
local time = require("time")

local M = {}

function M.settled(id: string, timeout: number): table
    local deadline = time.now():add(math.floor(timeout * time.SECOND))
    local last = "missing"
    repeat
        local job, err = jobs.get_job(id)
        assert(not err, tostring(err))
        if job then
            last = job.status
            local parked = job.slot and last == "pending" and not job.scheduled_at
                and job.wake_control_pending ~= true and job.wake_control_pending ~= 1
            local terminal = last == "done" or last == "dead" or last == "cancelled"
            if (terminal or parked) and time.now():before(deadline) then return job end
        end
        local remaining_ms = math.ceil((deadline:unix_nano() - time.now():unix_nano()) / time.MILLISECOND)
        if remaining_ms > 0 then time.after(tostring(math.min(remaining_ms, 50)) .. "ms"):receive() end
    until not time.now():before(deadline)
    error("job " .. id .. " did not settle, last status: " .. last)
end

return M
