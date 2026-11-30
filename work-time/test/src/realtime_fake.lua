-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local events = require("events")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string }): Result
    local sent, err = events.send("work.time.fixture.realtime", "component.changed", input.topic, { topic = input.topic })
    if not sent then return { success = false, error = tostring(err) } end
    return { success = true }
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
