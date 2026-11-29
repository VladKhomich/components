-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local security = require("security")

type Client = { [string]: (Client, unknown) -> (unknown, error?) }

local function call(method: string, input: unknown): (unknown, error?)
    local definition, err = contract.get("kickside.work.templates:templates")
    if err then return nil, err end
    if not definition then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Templates contract unavailable",
            details = { code = "contract_unavailable" } })
    end
    local opened, open_err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
    if open_err or not opened then return nil, open_err end
    local client = opened :: Client
    local handler = client[method]
    if not handler then
        return nil, errors.new({ kind = errors.INTERNAL, message = "Templates contract method unavailable",
            details = { code = "method_unavailable", method = method } })
    end
    return handler(client, input)
end

return { call = call }
