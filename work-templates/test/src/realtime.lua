-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local process = require("process")

local function notify(input: { topic: string }): ({ success: boolean }?, error?)
    local name = "work.templates.fixture." .. input.topic
    local pid, err = process.registry.lookup(name, process.registry.LOCAL)
    if err and not errors.is(err, errors.NOT_FOUND) then return nil, err end
    if pid then
        local _, send_err = process.send(pid, name)
        if send_err then return nil, send_err end
    end
    return { success = true }, nil
end

local function broadcast(): (nil, error)
    return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "The Templates harness expects targeted notifications" })
end

return { notify = notify, broadcast = broadcast }
