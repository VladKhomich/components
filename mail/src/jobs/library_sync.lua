-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local live = require("live")
local notify = require("notify")
local error_envelope = require("error_envelope")

type RefusedBroadcast = {record: {status: string}, realtime_refusal: {[string]: any}}

local function run(input: {payload: {seq: integer}}): (boolean | RefusedBroadcast | nil, error?)
    local changed, err = live.publish(input.payload.seq)
    if err then return nil, err end
    local broadcast_err, refusal: error?
    if changed then broadcast_err, refusal = notify.library() end
    local notice_err = error_envelope.cleanup(function() return nil, notify.retention() end, broadcast_err,
        "Mail retention notification failed")
    if notice_err then return nil, notice_err end
    if refusal then
        return {record = {status = "completed"}, realtime_refusal = error_envelope.encode(refusal)}, nil
    end
    return true, nil
end

return {run = run}
