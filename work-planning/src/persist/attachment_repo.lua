-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local planning_db = require("planning_db")

local function attach(tx: planning_db.Transaction, id: string, board: string): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_work_planning_attachment (attachment_id, board_id)
        VALUES ($1,$2) ON CONFLICT (attachment_id) DO NOTHING]], { id, board })
    return not err or nil, err
end

local function fence(tx: planning_db.Transaction, id: string, board: string): (boolean?, error?)
    local result, err = tx:execute([[UPDATE kickside_work_planning_attachment SET board_id = board_id
        WHERE attachment_id = $1 AND board_id = $2 AND retired_at_ms IS NULL]], { id, board })
    if err then return nil, err end
    if not result or result.rows_affected == 0 then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "Planning attachment is unavailable.",
            details = { code = "planning_attachment_unavailable" } })
    end
    return true, nil
end

local function retire(tx: planning_db.Transaction, id: string, now: integer): (boolean?, error?)
    local _, err = tx:execute([[UPDATE kickside_work_planning_attachment SET retired_at_ms = $1
        WHERE attachment_id = $2 AND retired_at_ms IS NULL]], { now, id })
    return not err or nil, err
end

local function delete(tx: planning_db.Transaction, attachment: string): (boolean?, error?)
    local _, err = tx:execute("DELETE FROM kickside_work_planning_attachment WHERE attachment_id = $1", { attachment })
    if err then return nil, err end
    return true, nil
end

return { attach = attach, fence = fence, retire = retire, delete = delete }
