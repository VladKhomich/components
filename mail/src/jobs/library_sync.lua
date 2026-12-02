-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local live = require("live")
local notify = require("notify")
local error_envelope = require("error_envelope")

local function run(input: {payload: {seq: integer}}): (boolean?, error?)
    local changed, err = live.publish(input.payload.seq)
    if err then return nil, err end
    local broadcast_err = changed and notify.library() or nil
    local notice_err = error_envelope.cleanup(function() return nil, notify.retention() end, broadcast_err,
        "Mail retention notification failed")
    if notice_err then return nil, notice_err end
    return true, nil
end

return {run = run}
