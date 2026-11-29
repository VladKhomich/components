-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local operations = require("operations")
local M = {}

function M.run(input)
    if input.key then
        return operations.create(input.board_id, "pack", input.key, input.key, input.data, true)
    end
    return funcs.call("kickside.work.jobs:operation_batch", input)
end

return M
