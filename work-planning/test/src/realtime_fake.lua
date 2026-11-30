-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local events = require("events")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string, data: unknown }): (Result?, error?)
    local sent, err = events.send("work_planning.fixture", input.topic, input.topic, input.data)
    if not sent then return nil, err end
    return { success = true }, nil
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
