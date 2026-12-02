-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local json = require("json")

local M = {}
local function db()
    local db = assert(sql.get("app:db"))
    return db
end
function M.set(board_id, fault)
    local db = db()
    assert(db:execute("INSERT INTO work_binding_fault (board_id,fault) VALUES ($1,$2) ON CONFLICT (board_id) DO UPDATE SET fault=excluded.fault", {board_id,fault}))
    db:release()
    return true
end
function M.read(board_id)
    local db = db()
    local rows = assert(db:query("SELECT * FROM work_binding_fault WHERE board_id=$1", {board_id}))
    db:release()
    return rows[1]
end
local function interrupted()
    return errors.new({kind=errors.UNAVAILABLE,retryable=true,message="binding test interrupted",details={code="binding_interrupted"}})
end
function M.prepare_install(input)
    local board_id = input.trigger and input.trigger.config and input.trigger.config.thread_id
    local row = board_id and M.read(board_id)
    if not row then return nil end
    local db = db()
    local installation = assert(json.encode(input))
    if row.installation then
        assert(require("values").equal(assert(json.decode(row.installation)), input))
    end
    assert(db:execute("UPDATE work_binding_fault SET installs=installs+1, installation=$1, fault=$2 WHERE board_id=$3",
        { installation, row.fault == "install" and "" or row.fault, board_id }))
    db:release()
    if row.fault == "install" then return interrupted() end
    return nil
end

function M.before_append(board_id)
    local row = M.read(board_id)
    if row then
        local db = db()
        assert(db:execute("UPDATE work_binding_fault SET appends=appends+1, fault='' WHERE board_id=$1", {board_id}))
        db:release()
        if row.fault == "append" then
            return errors.new({kind=errors.CONFLICT,message="binding schema head moved",details={reason="head_mismatch"}})
        end
    end
    return nil
end
return M
