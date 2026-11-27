-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local security = require("security")
local sql = require("sql")
local M = {}

function M.publish(board_id: string): error?
    local actor = security.actor()
    if not actor then return nil end
    local db, err = sql.get("app:db")
    if err or not db then return err end
    local armed, read_err = db:query("SELECT 1 FROM app_work_operation_race WHERE board_id = $1 AND actor_id = $2", { board_id, actor:id() })
    if read_err or not armed or #armed == 0 then db:release(); return read_err end
    local _, write_err = db:execute([[UPDATE kickside_work_operation SET key = 'owner-race'
        WHERE board_id = $1 AND kind = 'bulk' AND key = 'staged-owner']], { board_id })
    db:release()
    return write_err
end

return M
