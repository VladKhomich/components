-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

local function run()
    local board, err = work.board()
    if not board then return nil, err end
    return board:list_packs({})
end

return { run = run }
