-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local process = require("process")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string }): (Result?, error?)
    local name = "work_planning.fixture." .. input.topic
    local pid, err = process.registry.lookup(name, process.registry.LOCAL)
    if err and not errors.is(err, errors.NOT_FOUND) then return nil, err end
    if pid then
        local sent, send_err = process.send(pid, name, input.topic)
        if not sent then return nil, send_err end
    end
    return { success = true }, nil
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
