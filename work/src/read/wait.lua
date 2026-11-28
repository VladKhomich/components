-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local clock = require("clock")
local consts = require("consts")
local domain = require("domain")
local feeds = require("feeds")
local item_view = require("item_view")
local threads = require("threads")
local time = require("time")
local types = require("types")
local waiters = require("waiters")

local M = {}

local function check_item(ctx: types.WaitContext): (types.WaitMatch?, error?)
    local result, err = access.with_snapshot(ctx.board_id, nil,
        function(tx, board: domain.Board, _dialect: string): (types.WaitObservation?, error?)
            local item, err = item_view.find(tx, board, { id = ctx.item })
            if err then return nil, err end
            if not item then
                return nil, errors.new({ kind = errors.NOT_FOUND, message = "item not found", details = { code = "item_not_found" } })
            end
            local match: types.WaitMatch? = nil
            if item.life == "live" and item.work and item.work.regions then
                return nil, errors.new({ kind = errors.INVALID, message = "Work item waits require a single active state",
                    details = { code = "work_wait_parallel_unsupported" } })
            end
            if item.life == "live" and item.state == ctx.state then
                match = { id = item.item_id, state = ctx.state, version = item.version }
            end
            return { cursor = feeds.head(board), item = match }, nil
        end, nil, ctx.budget)
    if err or not result then return nil, err end
    local floor, floor_err = threads.prune_boundary(ctx.board_id)
    if floor_err or not floor then return nil, floor_err end
    result.cursor.floor = math.max(result.cursor.floor or 0, floor)
    ctx.cursor = result.cursor
    return result.item, nil
end

local function projection_unavailable(): error
    return errors.new({ kind = errors.UNAVAILABLE, message = "Work board projection is unavailable",
        details = { code = "work_wait_projection_unavailable" }, retryable = true })
end

local function await_change(waiter: table, observed: integer): (integer?, error?)
    while true do
        local notice, timed_out, err = waiters.wait_until_reached(waiter)
        if err or timed_out then return nil, err end
        local update = notice :: { status: string, last_seq: integer? }
        if update.status ~= "active" then return nil, projection_unavailable() end
        if update.last_seq and update.last_seq > observed then return update.last_seq, nil end
    end
end

local function follow(ctx: types.WaitContext): (types.WaitMatch?, error?)
    local pair, cursor_err = threads.projection_cursor(ctx.board_id, consts.PROJECTION_KIND)
    if cursor_err and not errors.is(cursor_err, errors.NOT_FOUND) then return nil, cursor_err end
    local cursor = pair and pair.cursor
    if not cursor or cursor.status ~= "active" then return nil, projection_unavailable() end

    local observed = (ctx.cursor :: domain.ChangesCursor).seq
    while not clock.passed(ctx.deadline) do
        local ms = math.max(1, math.ceil((ctx.deadline.ns - time.now():unix_nano()) / time.MILLISECOND))
        -- Register before the point read so a concurrent commit is read here or wakes the waiter.
        local waiter, listen_err = waiters.begin_wait(cursor.id, observed + 1, ms)
        if listen_err or not waiter then return nil, listen_err end
        local item, read_err = check_item(ctx)
        local next_seq: integer?, wait_err: error? = (ctx.cursor :: domain.ChangesCursor).seq, nil
        if not item and not read_err and (next_seq :: integer) <= observed then
            next_seq, wait_err = await_change(waiter, observed)
        end
        waiters.close_wait(waiter)
        if item or read_err then return item, read_err end
        if wait_err or not next_seq then return nil, wait_err end
        observed = next_seq
    end
    return nil, nil
end

function M.wait(board_id: string, id: string, state: string, timeout_ms: integer): (types.WaitResult?, error?)
    local deadline = clock.deadline(timeout_ms)
    local ctx: types.WaitContext = { board_id = board_id, item = id, state = state, budget = { deadline = deadline.at }, deadline = deadline }
    local item, read_err = check_item(ctx)
    if read_err then return nil, read_err end
    if not item then item, read_err = follow(ctx) end
    if read_err and not (read_err:kind() == errors.TIMEOUT and clock.passed(deadline)) then return nil, read_err end
    local cursor = ctx.cursor :: domain.ChangesCursor
    if item then return { status = "matched", cursor = cursor, item = item }, nil end
    return { status = "timed_out", cursor = cursor }, nil
end

return M
