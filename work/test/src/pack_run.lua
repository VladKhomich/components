-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local operations = require("operations")
local pack = require("pack")
local views = require("views")
local M = {}

function M.run(input)
    if input.view then
        return views.install(input.view.view_id, input.view.request, input.view.revision)
    end
    if input.step then return pack.batch(input.step) end
    if input.key then
        return operations.create(input.board_id, "pack", input.key, input.key, input.data, true)
    end
    return funcs.call("kickside.work.jobs:operation_batch", input)
end

return M
