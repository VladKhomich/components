-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Harness realtime binding accepts targeted notifications.
local events = require("events")
local process = require("process")
local uuid = require("uuid")
local M = {}
type Result = { success: boolean, error: string? }

function M.notify(input: { topic: string }): (Result?, error?)
    local system = "work_planning.fixture"
    local subscriber, lookup_err = process.registry.lookup(system .. "." .. input.topic, process.registry.LOCAL)
    if lookup_err and not errors.is(lookup_err, errors.NOT_FOUND) then return nil, lookup_err end
    if not subscriber then return { success = true }, nil end
    local delivery = uuid.v4()
    local subscription, subscribe_err = events.subscribe(system, delivery)
    if not subscription then return nil, subscribe_err end
    local sent, send_err = events.send(system, delivery, input.topic)
    if not sent then
        subscription:close()
        return nil, send_err
    end
    -- Keep the publisher open until the bus delivers its notice.
    subscription:channel():receive()
    subscription:close()
    return { success = true }, nil
end

function M.broadcast(): Result
    return { success = false, error = "board changes never broadcast to every client" }
end

return M
