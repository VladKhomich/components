-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")

local function instantiate(req)
    local catalog = require("catalog")
    return board.fail_apply(function() return catalog.instantiate(req.value, "request") end, req.after_commit)
end

local function write(req)
    local action = require("action")
    return board.fail_apply(function() return action.write(req.value) end)
end

return { instantiate = instantiate, write = write }
