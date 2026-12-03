-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local types = require("types")
local notifier = require("notifier")
local jobs = require("jobs")

local M = {}

local function broadcast(topic: string): (error?, error?)
    local definition, err = contract.get("kickside.contract:realtime")
    if err then return err, nil end
    local owner, open_err = definition:open()
    if open_err then
        if errors.is(open_err, errors.NOT_FOUND) then return nil, open_err end
        return open_err, nil
    end
    if not owner then return nil, nil end
    local result, send_err = (owner :: types.Realtime):broadcast({topic = topic})
    if send_err then return send_err, nil end
    if not result or type(result.success) ~= "boolean" then
        return errors.new({kind = errors.INTERNAL, message = "Realtime broadcast returned an invalid result"}), nil
    end
    if not result.success then
        return nil, errors.new({kind = errors.UNAVAILABLE, retryable = false,
            message = result.error or "Realtime service refused the broadcast",
            details = {code = "mail_realtime_refused"}})
    end
    return nil, nil
end

function M.library(): (error?, error?)
    return broadcast("mail.library")
end

function M.activity(): error?
    local err = broadcast("mail.activity")
    return err
end

function M.retention(): error?
    local _, err = notifier.notify({kind = "owner_eligibility_changed"})
    return err
end

function M.nudge(): error?
    local _, err = jobs.nudge_workers()
    return err
end

return M
