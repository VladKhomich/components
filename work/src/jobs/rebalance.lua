-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
-- The rebalance slot resolves the board identity live and appends bounded range events.
local storage_types = require("storage_types")
local json = require("json")
local component = require("component")
local consts = require("consts")
local database = require("database")
local codec = require("codec")
local job_repo = require("job_repo")
local deadline = require("deadline")
local read_threads = require("read_threads")
local threads = require("threads")
local maintenance = require("maintenance")
local types = require("types")

local receipts = require("receipts")
local limits = require("limits")
local M = {}

-- read_state resumes the stored cursor while the population is unchanged; a finished pass restarts only when a long rank remains.
local function read_state(db: storage_types.Executor, board_id: string): (storage_types.RebalanceState?, error?)
    local rows, err = job_repo.state(db, board_id, "rebalance")
    if err then return nil, err end
    if not rows or not rows[1] then
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "rebalance demand is missing", details = { code = "resource_not_found" } })
    end
    local key, decode_err = codec.need(rows[1], "key")
    if not key then return nil, decode_err end
    local total, count_err = item_repo.count(db, board_id)
    if not total then return nil, count_err end
    local initial: storage_types.RebalanceState = { offset = 0, total = total, direction = "left" }
    if key:sub(1, 1) ~= "{" then return initial, nil end
    local decoded, json_err = json.decode(key)
    if json_err then return nil, json_err end
    local state = decoded :: storage_types.RebalanceState
    if state.total ~= total then return initial, nil end
    if total > 0 and state.direction == "right" and state.offset == 0 then
        local long, rank_err = item_repo.has_long_rank(db, board_id, consts.LIMITS.rank_length)
        if rank_err then return nil, rank_err end
        if long then return initial, nil end
    end
    return state, nil
end

function M.batch(request: types.RebalanceRequest): (types.RebalanceResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local trace_context, trace_err = receipts.trace(request.trace_context, "work.rebalance")
    if trace_err then return nil, trace_err end
    local board_id = request.board_id
    local _, access_err = component.validate_access(board_id, (component.ACCESS.ADMIN :: integer))
    if access_err then return nil, access_err :: error end
    local until_at, deadline_err = deadline.bound(request.deadline)
    if deadline_err or not until_at then return nil, deadline_err end
    local c, cerr = read_threads.open()
    if not c then return nil, cerr end
    local caught, uerr = threads.catch_up(c, board_id, consts.PROJECTION_KIND, until_at, settings.projection_catchup_ticks)
    if uerr or not caught or not caught.done then
        return nil, uerr or errors.new({ details = { code = "contract_unavailable" },  kind = errors.UNAVAILABLE, retryable = true, message = "rebalance waits for the projection" })
    end
    local state, read_err = database.with_db(function(db): (storage_types.RebalanceState?, error?)
        return read_state(db, board_id)
    end)
    if not state then return nil, read_err end
    local total = state.total
    if total == 0 or (state.direction == "right" and state.offset == 0) then return { done = true }, nil end
    local count = math.min(settings.rebalance_batch, state.direction == "left" and (total - state.offset) or state.offset)
    local offset = state.direction == "left" and state.offset or (state.offset - count)
    local aerr = maintenance.rank_range(board_id,
        { offset = offset, total = total, direction = state.direction }, count, trace_context, until_at)
    if aerr then return nil, aerr end
    return { done = false }, nil
end

return M
