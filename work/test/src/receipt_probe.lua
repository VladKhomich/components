-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local M = {}

M.key = "atomic-projected-prefix"
local base = "apply/" .. M.key

function M.project_prefix(board_id: string, seq: integer)
    local db = assert(sql.get("app:db"))
    assert(db:execute("INSERT INTO work_receipt_probe (board_id, seq) VALUES ($1, $2)", { board_id, seq }))
    db:release()
end

-- Hide the receipt beyond the projected prefix when the retry samples its guard.
function M.before_find(board_id: string, subject: string)
    if not subject:match("^command:") then return end
    local db = assert(sql.get("app:db"))
    local armed = assert(db:query("SELECT seq FROM work_receipt_probe WHERE board_id = $1", { board_id }))
    if armed[1] then
        local tx = assert(db:begin())
        local rows = assert(tx:query("SELECT seq FROM kickside_work_receipt WHERE board_id = $1 AND command_key = $2",
            { board_id, base }))
        assert(#rows == 1 and tonumber(rows[1].seq) > tonumber(armed[1].seq))
        assert(tx:execute([[INSERT INTO work_receipt_probe_hidden
            SELECT * FROM kickside_work_receipt WHERE board_id = $1 AND command_key = $2]], { board_id, base }))
        assert(tx:execute("DELETE FROM kickside_work_receipt WHERE board_id = $1 AND command_key = $2", { board_id, base }))
        assert(tx:commit())
    end
    db:release()
end

function M.before_cover(board_id: string)
    local db = assert(sql.get("app:db"))
    local hidden = assert(db:query("SELECT board_id FROM work_receipt_probe_hidden WHERE board_id = $1", { board_id }))
    if hidden[1] then
        local tx = assert(db:begin())
        assert(tx:execute([[INSERT INTO kickside_work_receipt
            SELECT * FROM work_receipt_probe_hidden WHERE board_id = $1]], { board_id }))
        assert(tx:execute("DELETE FROM work_receipt_probe_hidden WHERE board_id = $1", { board_id }))
        assert(tx:execute("DELETE FROM work_receipt_probe WHERE board_id = $1", { board_id }))
        assert(tx:commit())
    end
    db:release()
end

function M.assert_recovered(board_id: string)
    local db = assert(sql.get("app:db"))
    local armed = assert(db:query("SELECT board_id FROM work_receipt_probe WHERE board_id = $1", { board_id }))
    db:release()
    assert(#armed == 0, "retry did not recover the receipt from the projected prefix")
end

return M
