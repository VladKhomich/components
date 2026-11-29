-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local events = require("events")
local funcs = require("funcs")
local live = require("live")
local logger = require("logger"):named("kickside.mail.local_repair")
local time = require("time")

local function run()
    local sub, err = events.subscribe("kickside.mail.publication", "stale")
    if err then return nil, err end
    local hints, lifecycle = sub:channel(), process.events()
    local retry_at = 0
    while true do
        local selected = channel.select({hints:case_receive(), lifecycle:case_receive()})
        if not selected.ok then sub:close(); return end
        if selected.channel == lifecycle then
            if selected.value.kind == process.event.CANCEL then sub:close(); return end
        elseif time.now():unix_nano() >= retry_at then
            local target = selected.value.data
            local marker, read_err = live.marker()
            if type(target) == "number" and not read_err and (not marker or marker < target) then
                local _, publish_err = funcs.call("kickside.mail.jobs:publish_local")
                read_err = publish_err
            end
            if read_err then
                logger:warn("Local Mail publication failed", {error = tostring(read_err)})
                retry_at = time.now():add(time.SECOND):unix_nano()
            end
        end
    end
end

return {run = run}
