-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local contract = require("contract")

local function read(method, input)
    local board = assert(contract.get("kickside.work:board"))
    local service = assert(board:open(assert(ctx.get("planning_board_provider"))))
    if method == "query" then input.budget = { rows = 1 } end
    local result, err = service[method](service, input)
    if not result then return nil, err end
    if ctx.get("planning_edit_after") == method then
        local written, write_err = service:apply({ board_id = input.board_id, key = "interleaved-date", mode = "atomic",
            ops = { { op = "set", item = ctx.get("planning_interleaved_sprint"), values = { planning_end = "2026-11-05" } } } })
        assert(written, tostring(write_err))
        assert(written.outcomes[1].status == "applied")
    end
    return result, nil
end

return {
    get = function(input) return read("get", input) end,
    get_schema = function(input) return read("get_schema", input) end,
    query = function(input) return read("query", input) end,
    plugin_context = function(input) return read("plugin_context", input) end,
}
