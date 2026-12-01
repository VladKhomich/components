-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Optional authorization lookups expose controlled native dependency failures.
local sql = require("sql")
local component = require("component")
local M = { ACCESS = component.ACCESS }
function M.fail(board_id: string, mask: integer, kind: string, after_migration: boolean?)
    local db = assert(sql.get("app:db"))
    assert(db:execute("INSERT INTO app_work_authorization_fault (board_id,mask,kind,armed) VALUES ($1,$2,$3,$4)",
        { board_id, mask, kind, after_migration and 0 or 1 }))
    db:release()
end
function M.arm_migration_failure(board_id: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("UPDATE app_work_authorization_fault SET armed=1 WHERE board_id=$1 AND armed=0", { board_id }))
    db:release()
end
function M.clear(board_id: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("DELETE FROM app_work_authorization_fault WHERE board_id=$1", { board_id }))
    db:release()
end
function M.calls(board_id: string, mask: integer): integer
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT calls FROM app_work_authorization_fault WHERE board_id=$1 AND mask=$2", { board_id, mask }))
    db:release()
    return assert(math.tointeger(tonumber(rows[1].calls)))
end
function M.fault(board_id: string, mask: integer): error?
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT kind FROM app_work_authorization_fault WHERE board_id=$1 AND mask=$2 AND armed=1", { board_id, mask }))
    if rows[1] and rows[1].kind == "" then
        assert(db:execute("UPDATE app_work_authorization_fault SET calls=calls+1 WHERE board_id=$1 AND mask=$2", { board_id, mask }))
        db:release()
        return nil
    end
    db:release()
    if rows[1] then return errors.new({ kind = rows[1].kind, message = "authorization dependency is offline", details = { code = "contract_unavailable" } }) end
    return nil
end

return M
