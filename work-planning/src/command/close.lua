-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local client = require("client")
local preview = require("preview")
local types = require("types")
local work = require("work")

local M = {}

function M.prepare(request: work.PrepareRequest, input: types.Preview): (work.PrepareResult?, error?)
    local snapshot = input.snapshot
    local _, err = preview.token(snapshot, input.token)
    if err then return nil, err end
    if snapshot.board_id ~= request.board_id or snapshot.sprint_id ~= request.item or request.transition ~= "close"
        or snapshot.head ~= request.as_of or snapshot.generation ~= request.generation then return nil, board.stale() end
    local current, read_err = preview.collect(snapshot, request)
    if not current then return nil, read_err end
    if current.sprint_version ~= snapshot.sprint_version or #current.members ~= #snapshot.members then return nil, board.stale() end
    local ops: { work.Op } = {}
    for i, member in ipairs(current.members) do
        local held = snapshot.members[i]
        if member.item_id ~= held.item_id or member.version ~= held.version then return nil, board.stale() end
        local op: work.Op = { op = "set", item = member.item_id, expect_version = member.version }
        if snapshot.rollover_id then
            op.values = { [board.SPRINT_FIELD] = { board = snapshot.board_id, item = snapshot.rollover_id } }
        else
            op.clear = { board.SPRINT_FIELD }
        end
        ops[#ops + 1] = op
    end
    return { ops = ops }, nil
end

function M.close(request: types.CloseRequest): (work.ApplyResult?, error?)
    local snapshot = request.snapshot
    local _, err = preview.token(snapshot, request.token)
    if err then return nil, err end
    local context, context_err = board.context(snapshot.board_id)
    if not context then return nil, context_err end
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    local result, apply_err = handle:apply({ board_id = snapshot.board_id, mode = "atomic", expected_head = snapshot.head,
        key = "planning-close/" .. request.key, source = "planning",
        origin = { close_key = request.key, sprint_id = snapshot.sprint_id, rollover_id = snapshot.rollover_id },
        ops = { { op = "transition", item = snapshot.sprint_id, transition = "close", expect_version = snapshot.sprint_version,
            input = { snapshot = snapshot, token = request.token } } } })
    if apply_err and (apply_err:details() or {}).code == "head_changed" then return nil, board.stale() end
    if result and not result.applied then
        for _, outcome in ipairs(result.outcomes) do
            local finding = outcome.findings and outcome.findings[1]
            if outcome.op <= #snapshot.members and finding and finding.code == "field_denied"
                and finding.field == board.SPRINT_FIELD then
                return nil, preview.selection_restricted()
            end
        end
    end
    return result, apply_err
end

return M
