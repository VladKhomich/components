-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- A read shares one scan allowance and the earlier of its caller and module deadlines.
local work_types = require("work_types")
local time = require("time")
local clock = require("clock")
local types = require("types")
local limits = require("limits")
local M = {}
function M.start(asked: work_types.ReadBudget?, now: time.Time?): (types.ReadAllowance?, error?)
    local rows = asked and asked.rows or 200000
    if math.tointeger(rows) == nil or rows < 1 or rows > 200000 then
        return nil, errors.new({ kind = errors.INVALID, message = "read scan allowance is 1..200000", details = { code = "invalid_read_budget" } })
    end
    local settings, err = limits.read()
    if err or not settings then return nil, err end
    local deadline = clock.deadline(settings.read_deadline_ms, now or time.now())
    if asked and asked.deadline then
        local at, err = time.parse(time.RFC3339, asked.deadline)
        if err or not at then return nil, errors.new({ kind = errors.INVALID, message = "read deadline is an instant", details = { code = "invalid_read_budget" } }) end
        if at:unix_nano() < deadline.ns then deadline = { at = asked.deadline, ns = at:unix_nano() } end
    end
    return { rows = rows, remaining = rows, deadline = deadline }, nil
end
function M.expired(allowance: types.ReadAllowance): boolean
    return allowance.remaining <= 0 or clock.passed(allowance.deadline, time.now())
end
function M.check(allowance: types.ReadAllowance, now: time.Time?): error?
    if clock.passed(allowance.deadline, now or time.now()) then
        return errors.new({ kind = errors.TIMEOUT, message = "read deadline passed", details = { code = "read_deadline" } })
    end
    return nil
end
function M.usage(allowance: types.ReadAllowance): (work_types.BudgetUsage?, error?)
    local now = time.now()
    local err = M.check(allowance, now)
    if err then return nil, err end
    return { rows_scanned = allowance.rows - allowance.remaining, rows_remaining = allowance.remaining,
        deadline_remaining_ms = math.max(0, math.floor((allowance.deadline.ns - now:unix_nano()) / 1000000)) }, nil
end

-- Point reads keep one deadline through snapshot work and reference resolution.
function M.run<T>(request: { budget: work_types.ReadBudget? }, read: (types.ReadContext) -> (T?, error?)): (T?, error?)
    local allowance, err = M.start(request.budget)
    if err or not allowance then return nil, err end
    local context: types.ReadContext = { allowance = allowance, admitted = {}, holders = {} }
    local result, rerr = read(context)
    if rerr then return nil, rerr end
    local expired = M.check(allowance)
    if expired then return nil, expired end
    return result, nil
end
return M
