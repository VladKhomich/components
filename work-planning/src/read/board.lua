-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local contract = require("contract")
local json = require("json")
local types = require("types")
local work = require("work")
local M = {}

M.PLUGIN = "kickside.work.planning:plugin"
M.SPRINT_FIELD = "planning_sprint"

function M.problem(kind: string, code: string, message: string): error
    return errors.new({ kind = kind, message = message, details = { code = code } })
end

function M.stale(): error
    return M.problem(errors.CONFLICT, "planning_snapshot_stale", "The board changed during the Planning request.")
end

function M.context(board_id: string): (work.PluginContext?, error?)
    local result, err = client.call("plugin_context", { board_id = board_id, plugin = M.PLUGIN })
    return result :: work.PluginContext?, err
end

local function same_stamp(method: string, input: work.Row, as_of: integer?): (work.Row?, error?)
    local raw, err = client.call(method, input)
    if not raw then return nil, err end
    local result = raw :: work.Row
    if result.as_of ~= as_of then return nil, M.stale() end
    return result, nil
end

function M.schema(board_id: string, as_of: integer?): (work.SchemaView?, error?)
    local result, err = same_stamp("get_schema", { board_id = board_id }, as_of)
    return result :: work.SchemaView?, err
end

function M.get(board_id: string, item: string, as_of: integer?): (work.GetResult?, error?)
    local result, err = same_stamp("get", { board_id = board_id, item = { id = item } }, as_of)
    return result :: work.GetResult?, err
end

function M.sprint(board_id: string, item: string, as_of: integer?): (work.GetResult?, error?)
    local result, err = M.get(board_id, item, as_of)
    if not result then return nil, err end
    if result.item.type ~= "sprint" or result.item.life ~= "live" then
        return nil, M.problem(errors.NOT_FOUND, "planning_sprint_unavailable", "Sprint not found on this board.")
    end
    return result, nil
end

function M.pages(request: work.QueryRequest, take: ({ work.ItemView }) -> (), limit: integer?): (boolean?, error?)
    local remaining = limit or 200000
    repeat
        request.limit = math.min(200, remaining)
        local raw, err = client.call("query", request :: work.Row)
        if not raw then return nil, err end
        local page = raw :: work.QueryResult
        if page.as_of ~= request.min_seq then return nil, M.stale() end
        take(page.items)
        remaining = remaining - #page.items
        if page.incomplete or page.reindexing then return false, nil end
        request.after = page.after
    until not request.after or remaining == 0
    return not request.after, nil
end

function M.estimates(board_id: string): (types.EstimateFields?, error?)
    local definition, err = contract.get("kickside.work.time:estimate_fields")
    if errors.is(err, errors.NOT_FOUND) or errors.is(err, errors.PERMISSION_DENIED) then return nil, nil end
    if not definition then return nil, err end
    local capability, open_err = definition:open()
    if errors.is(open_err, errors.NOT_FOUND) or errors.is(open_err, errors.PERMISSION_DENIED) then return nil, nil end
    if not capability then return nil, open_err end
    local result, field_err = capability:fields({ board_id = board_id })
    if field_err then return nil, field_err :: error end
    if type(result) == "table" and next(result) == nil and json.encode(result) == "{}" then return nil, nil end
    if type(result) ~= "table" or type(result.original) ~= "string" or result.original == ""
        or type(result.remaining) ~= "string" or result.remaining == "" then
        return nil, M.problem(errors.INTERNAL, "time_estimates_invalid", "Work Time returned invalid estimate fields.")
    end
    return { original = result.original, remaining = result.remaining }, nil
end

return M
