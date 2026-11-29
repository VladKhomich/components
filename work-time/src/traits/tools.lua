-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local types = require("types")

local function tool(invoke: (types.TimeClient, unknown) -> (unknown, error?)): (unknown) -> (unknown, error?)
    return function(input: unknown): (unknown, error?)
        local handle, err = client.time()
        if not handle then return nil, err end
        local out, call_err = invoke(handle, input)
        if not out then return nil, call_err end
        local result = out :: types.Row
        result.success = true
        return result, nil
    end
end

return {
    create = tool(function(handle, input) return handle:create(input) end),
    edit = tool(function(handle, input) return handle:edit(input) end),
    delete = tool(function(handle, input) return handle:delete(input) end),
    list = tool(function(handle, input) return handle:list(input) end),
    totals = tool(function(handle, input) return handle:totals(input) end),
}
