-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local domain = require("domain")
local gates = require("gates")
local M = {}

local GATE = "app_work_retention_restore"

function M.seed(board_id: string, item_id: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("INSERT INTO " .. GATE .. " (board_id,item_id,arrived,released) VALUES ($1,$2,0,0)", { board_id, item_id }))
    db:release()
end

function M.arrived(board_id: string): boolean
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT arrived FROM " .. GATE .. " WHERE board_id=$1", { board_id }))
    db:release()
    return rows[1] ~= nil and tonumber(rows[1].arrived) == 1
end

function M.release(board_id: string)
    local db = assert(sql.get("app:db"))
    assert(db:execute("UPDATE " .. GATE .. " SET released=1 WHERE board_id=$1", { board_id }))
    db:release()
    assert(gates.released(board_id, GATE))
end

function M.before_append(board_id: string, writes: { { events: { domain.Event } } }): error?
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            if event.type == "kickside.work.events:item.purged" then
                local db = assert(sql.get("app:db"))
                local rows = assert(db:query("UPDATE " .. GATE .. " SET arrived=1 WHERE board_id=$1 AND item_id=$2 AND arrived=0 RETURNING board_id",
                    { board_id, event.body.item }))
                db:release()
                if rows[1] then
                    gates.arrived()
                    local released, err = gates.wait_for_release(board_id, GATE)
                    if err then return err end
                    if not released then
                        return errors.new({ kind = errors.TIMEOUT, message = "purge append waits for its test release",
                            details = { code = "purge_append_gate_timeout" } })
                    end
                end
            end
        end
    end
    return nil
end

return M
