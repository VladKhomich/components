-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")

type ProjectionControl = types.ThreadClient & {
    pause_projection: (ProjectionControl, types.ThreadRequest) -> (unknown, error?),
    resume_projection: (ProjectionControl, types.ThreadRequest) -> (unknown, error?),
}

local M = { key = "atomic-unprojected", ProjectionControl = ProjectionControl }
local kind = "kickside.work:board_model"

function M.hold(client: ProjectionControl, board: string, writes: { { events: { types.Event } } }): boolean
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            if event.body.command_key == "apply/" .. M.key then
                assert(client:pause_projection({ thread_id = board, kind = kind }))
                local db = assert(sql.get("app:db"))
                assert(db:execute("INSERT INTO work_receipt_probe (board_id) VALUES ($1)", { board }))
                db:release()
                return true
            end
        end
    end
    return false
end

function M.resume(client: ProjectionControl, board: string)
    local db = assert(sql.get("app:db"))
    local held = assert(db:query("DELETE FROM work_receipt_probe WHERE board_id = $1 RETURNING board_id", { board }))
    db:release()
    if held[1] then assert(client:resume_projection({ thread_id = board, kind = kind })) end
end

return M
