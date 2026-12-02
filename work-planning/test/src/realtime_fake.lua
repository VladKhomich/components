-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local process = require("process")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string }): (Result?, error?)
    local topic = "work_planning.fixture." .. input.topic
    local subscriber, lookup_err = process.registry.lookup(topic, process.registry.LOCAL)
    if lookup_err and not errors.is(lookup_err, errors.NOT_FOUND) then return nil, lookup_err end
    if subscriber then
        local _, send_err = process.send(subscriber, topic, true)
        if send_err then return nil, send_err end
    end
    return { success = true }, nil
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
