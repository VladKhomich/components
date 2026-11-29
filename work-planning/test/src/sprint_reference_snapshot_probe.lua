-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local client = require("client")
local funcs = require("funcs")

local function read(method, input)
    local result, err = funcs.call("kickside.work.binding:" .. method, input)
    if not result then return nil, err end
    local sprint = ctx.get("planning_interleaved_sprint")
    if sprint and ctx.get("planning_edit_after") == method then
        local handle, open_err = client.board()
        if not handle then return nil, open_err end
        local written, write_err = handle:apply({ board_id = input.board_id, key = "interleaved-date", mode = "atomic",
            ops = { { op = "set", item = sprint, values = { planning_end = "2026-11-05" } } } })
        assert(written, tostring(write_err))
        assert(written.outcomes[1].status == "applied")
    end
    return result, nil
end

return {
    get = function(input) return read("get", input) end,
    plugin_context = function(input) return read("plugin_context", input) end,
}
