-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local client = require("client")
local types = require("types")

local function tool(invoke: (types.TemplatesClient, unknown) -> (unknown, error?)): (types.Map) -> (types.Map?, error?)
    return function(input: types.Map): (types.Map?, error?)
        local request: types.Map = {}
        for key, value in pairs(input) do request[key] = value end
        if request.board_id == nil then request.board_id = ctx.get("board_id") end
        local handle, err = client.templates()
        if not handle then return nil, err end
        local result, invoke_err = invoke(handle, request)
        if invoke_err then return nil, invoke_err end
        local answer = result :: types.Map
        answer.success = true
        return answer, nil
    end
end

return {
    list = tool(function(handle, input) return handle:list(input) end),
    publish = tool(function(handle, input) return handle:publish(input) end),
    archive = tool(function(handle, input) return handle:archive(input) end),
    instantiate = tool(function(handle, input) return handle:instantiate(input) end),
}
