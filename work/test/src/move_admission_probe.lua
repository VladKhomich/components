-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local M = {}
function M.change(board_id: string): error?
    local db, derr = sql.get("app:db")
    if not db then return derr end
    local rows, rerr = db:query("SELECT board_id FROM work_move_schema_race WHERE board_id = $1", { board_id })
    if rerr then db:release(); return rerr end
    if rows and rows[1] then
        local _, clear_err = db:execute("DELETE FROM work_move_schema_race WHERE board_id = $1", { board_id })
        if clear_err then db:release(); return clear_err end
        local _, uerr = db:execute("UPDATE kickside_work_board SET digest = digest || '-changed' WHERE board_id = $1", { board_id })
        if uerr then db:release(); return uerr end
    end
    db:release()
    return nil
end
return M
