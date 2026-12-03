-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
-- Rollup recompute records one bounded range under the board identity.
local component = require("component")
local consts = require("consts")
local database = require("database")
local codec = require("codec")
local job_repo = require("job_repo")
local failures = require("failures")
local deadline = require("deadline")
local read_threads = require("read_threads")
local threads = require("threads")
local maintenance = require("maintenance")
local types = require("types")
local domain = require("domain")

local receipts = require("receipts")
local limits = require("limits")
local M = {}

function M.batch(request: types.RecomputeRequest): (types.RecomputeResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local trace_context, trace_err = receipts.trace(request.trace_context, "work.recompute")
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
        return nil, uerr or errors.new({ details = { code = "contract_unavailable" }, kind = errors.UNAVAILABLE, retryable = true, message = "recompute waits for the projection" })
    end
    local demand, read_err = database.with_db(function(db): ({ row: domain.Row, state: domain.JsonObject, items: { string }? }?, error?)
        local pending, perr = job_repo.pending(db, board_id)
        if perr or pending then return nil, perr end
        local rows, rerr = job_repo.state(db, board_id, "recompute")
        if rerr or not rows or not rows[1] then
            return nil, rerr or errors.new({ kind = errors.NOT_FOUND, message = "recompute demand is missing", details = { code = "resource_not_found" } })
        end
        local row = rows[1]
        if row.status == "done" then return nil, nil end
        local state, decode_err = codec.stored(row.key, {} :: domain.JsonObject)
        if decode_err then return nil, decode_err end
        local items, ierr = item_repo.page_live_ids(db, board_id, state.after :: string, settings.rebuild_batch)
        if ierr then return nil, ierr end
        return { row = row, state = state, items = items }, nil
    end)
    if read_err then return nil, read_err end
    if not demand then return { done = true }, nil end
    local row, state, items = demand.row, demand.state, demand.items
    if not items or #items == 0 then
        local job_id, decode_err = codec.need(row, "job_id")
        if decode_err or job_id == nil then return nil, decode_err end

        local done, err = database.with_db(function(ex)
            return job_repo.finish_rebuild(ex, board_id, job_id, "recompute", row.key)
        end)
        if err then return nil, err end
        if done then
            local publish_err = failures.publish(board_id)
            if publish_err then return nil, publish_err end
        end
        return { done = done :: boolean }, nil
    end
    local aerr = maintenance.rebuild_range(board_id,
        { after = state.after :: string, through = items[#items], generation = state.generation :: integer }, trace_context, until_at)
    if aerr then return nil, aerr end
    return { done = false }, nil
end

return M
