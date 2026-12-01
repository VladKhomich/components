-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Waits on a component's work through the public Jobs status: the check reruns whenever a job owned by the component changes status.
local json = require("json")
local time = require("time")
local channel = require("channel")
local jobs = require("jobs")
local M = {}

local function snapshot(owner_id: string): string
    local found = assert(jobs.list_owner_jobs({ kind = "component", id = owner_id }, {}))
    local parts: { string } = {}
    for _, job in ipairs(found) do
        parts[#parts + 1] = json.encode({ job.id, job.status, job.scheduled_at, job.last_error })
    end
    table.sort(parts)
    return table.concat(parts, "\n")
end

function M.until_ready(owner_id: string, budget: string, check: () -> boolean): boolean
    local ready = check()
    if ready then return true end
    local until_at = assert(time.after(budget))
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local seen = snapshot(owner_id)
    while not ready do
        if channel.select({ ticks:case_receive(), until_at:case_receive() }).channel == until_at then break end
        local current = snapshot(owner_id)
        if current ~= seen then
            seen = current
            ready = check()
        end
    end
    ticker:stop()
    return ready or check()
end

return M
