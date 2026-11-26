-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local planning_db = require("planning_db")

local function delete(tx: planning_db.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_planning_attachment WHERE attachment_id = $1", { attachment })
    if err then return nil, err end
    return true, nil
end

return { delete = delete }
