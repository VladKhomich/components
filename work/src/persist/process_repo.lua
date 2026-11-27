-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local storage = require("storage")
local types = require("types")

local M = {}

function M.approvals(db: storage.Executor, board_id: string, item_id: string, visit: integer): ({ types.Row }?, error?)
    return db:query([[SELECT actor,decision,at FROM kickside_work_approval
        WHERE board_id=$1 AND item_id=$2 AND visit=$3 ORDER BY at,actor]], { board_id, item_id, visit })
end

return M
