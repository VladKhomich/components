-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local process = require("process")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string }): Result
    local name = "work.time.fixture.realtime." .. input.topic
    local pid, lookup_err = process.registry.lookup(name, process.registry.LOCAL)
    if lookup_err and not errors.is(lookup_err, errors.NOT_FOUND) then
        return { success = false, error = tostring(lookup_err) }
    end
    if pid then
        local _, send_err = process.send(pid, name)
        if send_err then return { success = false, error = tostring(send_err) } end
    end
    return { success = true }
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
