-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local M = {}

function M.set_pause(board_id: string, value: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("INSERT INTO work_test_pack_pause (board_id, value) VALUES ($1, $2) ON CONFLICT (board_id) DO UPDATE SET value = excluded.value",
        { board_id, value }))
    db:release()
end

function M.refuse(board_id: string, phase: string): error?
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT value FROM work_test_pack_pause WHERE board_id = $1", { board_id }))
    db:release()
    if rows[1] and rows[1].value == phase then
        return errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "pack execution is interrupted",
            details = { code = "pack_test_interrupted" } })
    end
    return nil
end

return M
