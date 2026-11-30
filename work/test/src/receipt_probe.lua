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
            local origin = event.body.origin
            if event.type == "kickside.work.events:command.recorded" and origin and origin.fixture == M.key then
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

function M.cover(client: ProjectionControl, board: string, target: unknown): error?
    local db = assert(sql.get("app:db"))
    if target ~= nil then
        local held = assert(db:query("SELECT board_id FROM work_receipt_probe WHERE board_id = $1", { board }))
        db:release()
        if held[1] then
            return errors.new({ kind = errors.TIMEOUT, message = "fixture projection remains paused",
                details = { code = "fixture_ack_lost" } })
        end
        return nil
    end
    local held = assert(db:query("DELETE FROM work_receipt_probe WHERE board_id = $1 RETURNING board_id", { board }))
    db:release()
    if held[1] then
        local _, err = client:resume_projection({ thread_id = board, kind = kind })
        return err
    end
    return nil
end

return M
