-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
-- Rollup recompute records one bounded range under the board identity.
local security = require("security")
local time = require("time")
local component = require("component")
local consts = require("consts")
local database = require("database")
local codec = require("codec")
local job_repo = require("job_repo")
local failures = require("failures")
local deadline = require("deadline")
local read_threads = require("read_threads")
local threads = require("threads")
local types = require("types")
local domain = require("domain")

local receipts = require("receipts")
local config = require("config")
local limits = require("limits")
local M = {}

function M.batch(request: types.RecomputeRequest): (types.RecomputeResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local trace_context, trace_err = receipts.trace(request.trace_context, "work." .. config.kind)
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
        return nil, uerr or errors.new({ details = { code = "contract_unavailable" },  kind = errors.UNAVAILABLE, retryable = true, message = config.kind .. " waits for the projection" })
    end
    local db, derr = database.open()
    if not db then return nil, derr end
    local pending, perr = job_repo.pending(db, board_id)
    if perr or #(pending or {}) > 0 then
        db:release()
        return nil, perr or errors.new({ details = { code = "contract_unavailable" }, kind = errors.UNAVAILABLE, retryable = true, message = "recompute waits for generated rows" })
    end
    local rows, rerr = job_repo.demand(db, board_id, config.kind)
    if rerr or not rows or not rows[1] then
        db:release()
        return nil, rerr or errors.new({ details = { code = "resource_not_found" },  kind = errors.NOT_FOUND, message = config.kind .. " demand is missing" })
    end
    if rows[1].status == "done" then db:release(); return { done = true }, nil end
    local state, decode_err = codec.stored(rows[1].key, {} :: domain.JsonObject)
    if decode_err then db:release(); return nil, decode_err end

    local after = state.after :: string
    local items, ierr = item_repo.page_live_ids(db, board_id, after, settings.rebuild_batch)
    db:release()
    if ierr then return nil, ierr end
    if not items or #items == 0 then
        local job_id, decode_err = codec.need(rows[1], "job_id")
        if decode_err or job_id == nil then return nil, decode_err end

        local done, err = database.with_db(function(ex)
            return job_repo.finish_rebuild(ex, board_id, job_id, config.kind, rows[1].key)
        end)
        if done then failures.publish(board_id) end
        return { done = done }, err
    end
    local event: domain.Event = { trace_context = trace_context, type = config.event, subject = config.kind, body = {
        recompute = { after = after, through = items[#items], generation = state.generation :: integer },
        actor = (security.actor() :: security.Actor):id(), at = time.now():utc():format("2006-01-02T15:04:05.000000000Z"), source = config.kind,
    } }
    local _, aerr = threads.append(c, board_id, { { group = config.kind, events = { event }, ops = {}, caller_expect = false } })
    if aerr then return nil, aerr end
    return { done = false }, nil
end

return M
