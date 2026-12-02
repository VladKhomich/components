-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local estimate = require("estimate")
local json = require("json")
local schemas = require("schemas")
local types = require("types")
local board = require("board")
local context = require("context")
local worklog = require("worklog")
local worklogs = require("worklogs")
local totals = require("totals")
local summary = require("summary")
local names = require("names")
local M = {}

function M.validate(method: string, input: unknown): error?
    local ok, err = json.validate(schemas[method].input, input)
    if ok then return nil end
    return errors.new({ kind = errors.INVALID, message = "Invalid Time " .. method .. " request: " .. tostring(err),
        details = { code = "invalid_request" } })
end

local function mutation(method: string, input: unknown): (unknown, error?)
    local err = M.validate(method, input)
    if err then return nil, err end
    return worklog[method](input)
end

function M.create(input: unknown): (unknown, error?) return mutation("create", input) end
function M.edit(input: unknown): (unknown, error?) return mutation("edit", input) end
function M.delete(input: unknown): (unknown, error?) return mutation("delete", input) end

function M.list(input: unknown): (types.Listing?, error?)
    local err = M.validate("list", input)
    if err then return nil, err end
    local result, failure = worklogs.list(input :: types.Request)
    if failure or not result then return nil, failure end
    local name_err = names.attach(result.entries)
    if name_err then return nil, name_err end
    return result, nil
end

function M.totals(input: unknown): (types.Report?, error?)
    local err = M.validate("totals", input)
    if err then return nil, err end
    local result, failure = totals.totals(input :: types.Request)
    if failure or not result then return nil, failure end
    if result.groups then
        local name_err = names.attach(result.groups)
        if name_err then return nil, name_err end
    end
    return result, nil
end

function M.summary(input: unknown): (types.SummaryResult?, error?)
    local err = M.validate("summary", input)
    if err then return nil, err end
    local request = input :: { board_id: string, items: { string } }
    return summary.summary(request.board_id, request.items)
end

function M.context(input: unknown): (types.TimeContext?, error?)
    local err = M.validate("context", input)
    if err then return nil, err end
    return context.context(input :: { board_id: string, item: string? })
end

function M.estimate_fields(input: unknown): ({ original: string?, remaining: string? }?, error?)
    local err = M.validate("estimate_fields", input)
    if err then return nil, err end
    local request = input :: { board_id: string }
    local context, read_err = board.context(request.board_id)
    if read_err and errors.is(read_err, errors.NOT_FOUND) and (read_err:details() or {}).code == "plugin_inactive" then
        return table.create(0, 1), nil
    end
    if not context then return nil, read_err end
    return { original = estimate.ORIGINAL, remaining = estimate.REMAINING }, nil
end

return M
