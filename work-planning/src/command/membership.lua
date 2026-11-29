-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local client = require("client")
local dates = require("dates")
local mapping = require("mapping")
local types = require("types")
local work = require("work")
local M = {}

type Membership = { item: string, expected_version: integer, sprint_id: string? }
type Plan = { board_id: string, sprint_id: string, key: string, changes: { Membership } }
type Move = { board_id: string, item: string, key: string, expected_version: integer, start: string, finish: string }
M.Plan = Plan
M.Move = Move

local function apply(board_id: string, key: string, source: string, ops: { work.Op }, origin: work.JsonObject?): (unknown, error?)
    local handle, open_err = client.board()
    if not handle then return nil, open_err end
    return handle:apply({ board_id = board_id, key = key, source = source, mode = "atomic", ops = ops, origin = origin })
end

function M.plan_sprint(request: Plan): (unknown, error?)
    local ops: { work.Op } = {}
    local seen: { [string]: boolean } = {}
    for _, change in ipairs(request.changes) do
        if seen[change.item] then
            return nil, board.problem(errors.INVALID, "planning_duplicate_item", "Plan each item once.")
        end
        seen[change.item] = true
        local op: work.Op = { op = "set", item = change.item, expect_version = change.expected_version }
        if change.sprint_id then
            if change.sprint_id ~= request.sprint_id then
                return nil, board.problem(errors.INVALID, "planning_sprint_mismatch", "Each assignment must name the sprint being planned.")
            end
            op.values = { [board.SPRINT_FIELD] = { board = request.board_id, item = request.sprint_id } }
        else
            op.clear = { board.SPRINT_FIELD }
        end
        ops[#ops + 1] = op
    end
    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local sprint, read_err = board.sprint(request.board_id, request.sprint_id, context.as_of)
    if not sprint then return nil, read_err end
    if sprint.item.state ~= "planned" and sprint.item.state ~= "active" then
        return nil, board.problem(errors.INVALID, "planning_sprint_ineligible", "Choose a planned or active sprint.")
    end
    return apply(request.board_id, request.key, "planning.plan_sprint", ops, { sprint_id = request.sprint_id })
end

function M.move_dates(request: Move): (unknown, error?)
    local start, finish = dates.iso_time(request.start), dates.iso_time(request.finish)
    if not start or not finish then
        return nil, board.problem(errors.INVALID, "planning_invalid_date", "Choose valid start and end dates.")
    end
    if start > finish then
        return nil, board.problem(errors.INVALID, "planning_dates_out_of_order", "Start must be on or before end.")
    end
    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local found, read_err = board.get(request.board_id, request.item, context.as_of)
    if not found then return nil, read_err end
    local item_type = found.item.type
    local first, last = "planning_start", "planning_end"
    if item_type ~= "sprint" then
        local schema, schema_err = board.schema(request.board_id, context.as_of)
        if not schema then return nil, schema_err end
        local mapped, map_err = mapping.roadmap(schema.compiled :: work.Compiled, (context.config or {}) :: types.Config)
        if not mapped then return nil, map_err end
        local period = mapped[item_type]
        if not period then
            return nil, board.problem(errors.INVALID, "planning_date_type", "Choose a sprint, milestone, or configured epic.")
        end
        first, last = period.start, period.finish
    end
    return apply(request.board_id, request.key, "planning.move_dates", {
        { op = "set", item = request.item, expect_version = request.expected_version, values = { [first] = start, [last] = finish } },
    })
end

return M
