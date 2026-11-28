-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local clock = require("clock")
local budget = require("budget")

local function run(input: { elapsed_ms: integer, caller_ms: integer? }): (boolean?, error?)
    local now = time.now():utc()
    local asked = input.caller_ms and { deadline = clock.deadline(input.caller_ms, now).at } or nil
    local allowance, err = budget.start(asked, now)
    if err or not allowance then return nil, err end
    local expired = budget.check(allowance, now:add(input.elapsed_ms * time.MILLISECOND))
    if expired then return nil, expired end
    return true, nil
end

return { run = run }
