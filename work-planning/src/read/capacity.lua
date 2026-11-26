-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local capacity_repo = require("capacity_repo")
local mapping = require("mapping")
local planning_db = require("planning_db")
local report = require("report")
local types = require("types")
local work = require("work")
local M = {}

local OPEN = { "triage", "backlog", "unstarted", "started" }
type Request = { board_id: string, sprint_id: string?, budget: work.ReadBudget? }
M.Request = Request

local function eligible_types(schema: work.Compiled, sprint: string?): { string }
    local ids: { string } = {}
    if not sprint then return ids end
    for _, item_type in ipairs(schema.item_types) do
        for _, field in ipairs(item_type.fields) do
            if field == sprint then ids[#ids + 1] = item_type.id; break end
        end
    end
    return ids
end

local function selection(board: work.Compiled, request: Request, workload: boolean, fields: mapping.Workload): (work.Where?, string?)
    local category: work.Where = { field = "category", op = workload and "in" or "neq",
        value = workload and OPEN or "canceled" }
    if request.sprint_id and fields.sprint then
        return { ["and"] = { category, {
            field = fields.sprint, op = "eq", value = { board = request.board_id, item = request.sprint_id },
        } } }, fields.sprint
    end
    local ids = eligible_types(board, fields.sprint)
    if #ids == 0 or request.sprint_id then return nil, nil end
    return { ["and"] = { category, { field = "type", op = "in", value = ids } } }, "type"
end

local function read(request: Request, workload: boolean): (types.CapacityReport?, error?)
    local context, err = board.context(request.board_id)
    if not context then return nil, err end
    local schema, schema_err = board.schema(request.board_id, context.as_of)
    if not schema then return nil, schema_err end
    local held: types.Capacity = { rows = {} }
    if request.sprint_id then
        local sprint, read_err = board.sprint(request.board_id, request.sprint_id, schema.as_of)
        if not sprint then return nil, read_err end
        local capacity, storage_err = planning_db.with_db(function(ex: planning_db.DB): (types.Capacity?, error?)
            return capacity_repo.get(ex, context.attachment_id :: string, request.sprint_id :: string)
        end)
        if not capacity then return nil, storage_err end
        held = capacity
    elseif not workload then
        return nil, board.problem(errors.INVALID, "planning_sprint_required", "Choose a sprint.")
    end

    local unit = held.unit
    if not request.sprint_id then unit = "minutes" end
    local time_fields: types.EstimateFields? = nil
    if unit == "minutes" then
        local found, field_err = board.estimates(request.board_id)
        if field_err then return nil, field_err end
        time_fields = found
    end
    local compiled = schema.compiled :: work.Compiled
    local fields = mapping.workload(compiled, (context.config or {}) :: types.Config, time_fields)
    local original = unit == "points" and fields.points or fields.original
    local remaining = workload and fields.remaining or nil
    local result: types.CapacityReport = {
        unit = unit, version = held.version, rows = table.create(1, 0), total = report.bucket(), unassigned = report.bucket(),
        estimates_available = original ~= nil, caller_visible = true, incomplete = false, as_of = schema.as_of :: integer,
    }
    local people: { [string]: types.Person } = {}
    local total_capacity: number? = nil
    for _, row in ipairs(held.rows) do
        report.person(people, row.person).capacity = row.amount
        total_capacity = (total_capacity or 0) + row.amount
    end
    result.total.capacity = total_capacity

    local where, order = selection(compiled, request, workload, fields)
    if where and unit then
        local complete, page_err = board.pages({
            board_id = request.board_id, where = where, order = { field = order :: string },
            min_seq = schema.as_of, budget = request.budget,
        }, function(items: { work.ItemView })
            for _, item in ipairs(items) do
                local id = fields.assignee and report.assignee(item.values[fields.assignee]) or nil
                local target = id and report.person(people, id) or result.unassigned
                local estimate = report.amount(item, original, remaining)
                report.add(target, estimate)
                report.add(result.total, estimate)
            end
        end)
        if page_err then return nil, page_err end
        result.incomplete = complete ~= true
    end
    for _, row in pairs(people) do result.rows[#result.rows + 1] = row end
    table.sort(result.rows, function(a: types.Person, b: types.Person): boolean return a.person < b.person end)
    return result, nil
end

function M.check_capacity(request: Request): (types.CapacityReport?, error?)
    return read(request, false)
end

function M.workload(request: Request): (types.CapacityReport?, error?)
    return read(request, true)
end

return M
