-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local work = require("work")
local M = {}
function M.change(board_id: string): error?
    local db, derr = sql.get("app:db")
    if not db then return derr end
    local armed, rerr = db:query("DELETE FROM work_move_schema_race WHERE board_id = $1 RETURNING board_id", { board_id })
    db:release()
    if rerr or not armed or not armed[1] then return rerr end
    local board, err = work.board()
    if err or not board then return err end
    local updated, update_err = board:apply_schema({ board_id = board_id, declaration = {
        fields = { { code = "title", form = "text", track = true, title = "Changed during admission" } },
    } })
    assert(updated and updated.class ~= "unchanged", tostring(update_err))
    return nil
end
return M
