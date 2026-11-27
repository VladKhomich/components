-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")

type Body = { [string]: unknown }

local function call(method: string, request: Body): (unknown, error?)
    local definition, err = contract.get("kickside.work.time:time")
    if err then return nil, err end
    local client, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err or not client then return nil, open_err end
    return client[method](client, request)
end

return { call = call }
