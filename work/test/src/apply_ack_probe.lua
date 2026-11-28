-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local types = require("types")

type Cursor = { last_seq: integer, status: string }
type TestThreadClient = types.ThreadClient & { pause_projection: (TestThreadClient, types.ThreadRequest) -> (unknown, error?) }
type Call = (string, types.ThreadRequest) -> (unknown, error?)

local M = { TestThreadClient = TestThreadClient }
local kind = "kickside.work:board_model"

function M.after_append(client: TestThreadClient, board_id: string, writes: {{events: {types.Event}}}, seq: integer)
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            local key = event.body.command_key
            if key == "apply/ack-append" or key == "apply/ack-replay" then
                local caught = assert(client:catch_up_projection({ thread_id = board_id, kind = kind, max_ticks = 1000 }))
                    :: { last_seq: integer }
                assert(caught.last_seq == seq, "command must be projected before the later write")
                assert(client:pause_projection({ thread_id = board_id, kind = kind }))
                local db = assert(sql.get("app:db"))
                assert(db:execute("INSERT INTO work_apply_ack_hold (board_id) VALUES ($1)", { board_id }))
                db:release()
                local item = ((event.body.receipt :: types.Receipt).result.outcomes :: {{item: string}})[1].item
                assert(client:append_events({ writes = { { thread_id = board_id, events = {
                    { type = "kickside.work.events:item.ranked", subject = "command", body = { item = item } },
                } } } }))
                return
            end
        end
    end
end

function M.covered(client: types.ThreadClient, input: types.ThreadRequest): (types.CatchUp?, error?)
    if input.kind ~= kind or type(input.target_seq) ~= "number" then return nil, nil end
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT board_id FROM work_apply_ack_hold WHERE board_id = $1", { input.thread_id }))
    db:release()
    if not rows[1] then return nil, nil end
    local pair, err = client:get_projection_cursor({ thread_id = input.thread_id, kind = kind })
    if err or not pair then return nil, err end
    local cursor = (pair :: { cursor: Cursor }).cursor
    if cursor.status == "paused" and cursor.last_seq >= input.target_seq then
        return { done = true, last_seq = cursor.last_seq }, nil
    end
    return nil, nil
end

function M.release(call: Call, board_id: string): integer
    local args = { thread_id = board_id, kind = kind }
    local pair = assert(call("get_projection_cursor", args)) :: { cursor: Cursor }
    local projections = assert(call("list_projections", { thread_id = board_id })) :: { event_count: integer }
    assert(pair.cursor.status == "paused", "later append must still be held")
    local seq = pair.cursor.last_seq
    assert(projections.event_count == seq + 1, "one later append must be pending")
    assert(call("resume_projection", args))
    local db = assert(sql.get("app:db"))
    assert(db:execute("DELETE FROM work_apply_ack_hold WHERE board_id = $1", { board_id }))
    db:release()
    return seq
end

return M
