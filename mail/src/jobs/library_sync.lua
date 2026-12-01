-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local notify = require("notify")

local function run(input: {payload: {seq: integer}}): (boolean?, error?)
    local published, err = funcs.call("kickside.mail.jobs:publish_local", input.payload.seq)
    if err then return nil, err end
    notify.retention()
    return published :: boolean, nil
end

return {run = run}
