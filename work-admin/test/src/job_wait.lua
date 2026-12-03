-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Waits on a component's work through the public Jobs status: the check reruns whenever a job the component owned
-- when the wait started changes status, within one bounded wait.
local json = require("json")
local time = require("time")
local channel = require("channel")
local jobs = require("jobs")
local M = {}

local function snapshot(ids: { string }): string
    local parts: { string } = {}
    for _, id in ipairs(ids) do
        local job = assert(jobs.get_job(id))
        parts[#parts + 1] = json.encode({ job.id, job.status, job.scheduled_at, job.last_error })
    end
    return table.concat(parts, "\n")
end

function M.until_ready(owner_id: string, check: () -> boolean): boolean
    local ready = check()
    if ready then return true end
    local ids: { string } = {}
    for _, job in ipairs(assert(jobs.list_owner_jobs({ kind = "component", id = owner_id }, {}))) do
        ids[#ids + 1] = job.id
    end
    table.sort(ids)
    local until_at = time.after("60s")
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local seen = snapshot(ids)
    ready = check()
    while not ready do
        if channel.select({ ticks:case_receive(), until_at:case_receive() }).channel == until_at then break end
        local current = snapshot(ids)
        if current ~= seen then
            seen = current
            ready = check()
        end
    end
    ticker:stop()
    return ready or check()
end

return M
