-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local move = require("move")
local M = {}
function M.run(input)
    return move.batch(input.owner)
end
return M
