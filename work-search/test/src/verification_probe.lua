-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local ctx = require("ctx")
local funcs = require("funcs")

local function query(input: { [string]: unknown }): (unknown, error?)
    local item = ctx.get("search_interleave_item")
    if item and input.where and input.where.field == "id" then
        local written, err = client.call("apply", { board_id = input.board_id, key = "search-verification-interleave",
            ops = { { op = "set", item = item, values = { title = "Edited beryl" } } } })
        assert(written, tostring(err))
        assert(written.outcomes[1].status == "applied")
    end
    return funcs.call("kickside.work.service:query", input)
end

return { query = query }
