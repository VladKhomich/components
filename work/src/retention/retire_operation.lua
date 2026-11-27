-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local threads = require("threads")
local rows = require("rows")
local M = {}

function M.run(input: { board_id: string, kind: string, key: string }): (boolean?, error?)
    local retired, err = rows.retire_operation(threads.retire, input.board_id, input.kind, input.key)
    return retired, err
end

return M
