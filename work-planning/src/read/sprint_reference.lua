-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local dates = require("dates")
local mapping = require("mapping")
local types = require("types")
local capacity_repo = require("capacity_repo")
local planning_db = require("planning_db")
local work = require("work")
local M = {}

type Resolve = { board_id: string, item: string, work_date: string, sprint_id: string? }
type Report = { board_id: string, sprint_id: string, limit: integer }
type Result = { available: true, items: { string }, as_of: integer, coverage: string,
    unit: types.CapacityUnit, points_field: string? }
type Unavailable = { available: false }
type Outcome = Result | Unavailable
M.Resolve = Resolve
M.Report = Report
M.Result = Result

local function inactive(err: error?): boolean
    return err ~= nil and errors.is(err, errors.NOT_FOUND) and (err:details() or {}).code == "plugin_inactive"
end

local function candidate(request: Resolve, id: string, as_of: integer?): (string?, error?)
    local found, err = board.sprint(request.board_id, id, as_of)
    if errors.is(err, errors.NOT_FOUND) then return nil, nil end
    if err or not found then return nil, err end
    local first, last = found.item.values.planning_start, found.item.values.planning_end
    if dates.within(request.work_date, first, last) then return id, nil end
    return nil, nil
end

function M.resolve(request: Resolve): ({ sprint_id: string? }?, error?)
    if not dates.iso_date(request.work_date) then
        return nil, board.problem(errors.INVALID, "planning_invalid_date", "Work date must be an ISO calendar date.")
    end
    local context, err = board.context(request.board_id)
    if inactive(err) then return table.create(0, 1), nil end
    if not context then return nil, err end
    local item, read_err = board.get(request.board_id, request.item, context.as_of)
    if not item then return nil, read_err end
    if item.item.life ~= "live" then
        return nil, board.problem(errors.NOT_FOUND, "planning_item_unavailable", "Item not found on this board.")
    end
    if request.sprint_id then
        local id, sprint_err = candidate(request, request.sprint_id, context.as_of)
        if sprint_err then return nil, sprint_err end
        if id then return { sprint_id = id }, nil end
    end
    local result: { sprint_id: string? } = table.create(0, 1)
    local membership = item.item.values[board.SPRINT_FIELD] :: work.Target?
    if membership and membership.board == request.board_id and membership.item ~= request.sprint_id then
        local id, sprint_err = candidate(request, membership.item, context.as_of)
        if sprint_err then return nil, sprint_err end
        result.sprint_id = id
    end
    return result, nil
end

function M.report(request: Report): (Outcome?, error?)
    local context, err = board.context(request.board_id)
    if inactive(err) then return { available = false }, nil end
    if not context then return nil, err end
    local schema, schema_err = board.schema(request.board_id, context.as_of)
    if not schema then return nil, schema_err end
    local sprint, read_err = board.sprint(request.board_id, request.sprint_id, schema.as_of)
    if not sprint then return nil, read_err end
    local at = schema.as_of :: integer
    local capacity, capacity_err = planning_db.with_db(function(ex: planning_db.DB): (types.Capacity?, error?)
        return capacity_repo.get(ex, context.attachment_id :: string, request.sprint_id)
    end)
    if not capacity then return nil, capacity_err end
    local fields = mapping.workload(schema.compiled :: work.Compiled, (context.config or {}) :: types.Config)
    local result: Result = { available = true, items = {}, as_of = at, coverage = "complete", unit = capacity.unit or "minutes",
        points_field = capacity.unit == "points" and fields.points or nil }
    if not fields.sprint then return result, nil end

    local complete, page_err = board.pages({
        board_id = request.board_id, min_seq = at,
        where = { field = fields.sprint, op = "eq", value = { board = request.board_id, item = request.sprint_id } },
        order = { field = fields.sprint },
    }, function(items: { work.ItemView })
        for _, item in ipairs(items) do result.items[#result.items + 1] = item.id end
    end, request.limit)
    if page_err then return nil, page_err end
    if not complete then result.coverage = "limited" end
    return result, nil
end

return M
