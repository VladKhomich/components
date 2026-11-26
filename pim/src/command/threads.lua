-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local event_bounds = require("event_bounds")
local failure = require("failure")
local narrow = require("narrow")
local read_threads = require("read_threads")
local types = require("types")

local M = { open = read_threads.open }

function M.catch_up(client: types.ThreadsClient, thread_id: string, kind: string, deadline: clock.Deadline, target_seq: integer?): (types.ThreadCatchUp?, error?)
    local result, err = client:catch_up_projection({ thread_id = thread_id, kind = kind,
        projection_key = "default", cursor_key = "default", max_ticks = 1000, deadline = deadline.at, target_seq = target_seq })
    if err then return nil, errors.wrap(err, "projection catch-up failed") end
    local done = result ~= nil and result.done == true
    local last_seq = result and narrow.int(result.last_seq)
    if done and not last_seq then
        return nil, errors.new({ kind = errors.INTERNAL, message = "catch-up reported no last_seq", details = { code = "internal" } })
    end
    return { done = done, last_seq = last_seq }, nil
end

function M.append(client: types.ThreadsClient, thread_id: string, events: { types.Event }, expect: types.ThreadExpect?,
    reserve: (() -> (boolean?, error?))?): (integer?, error?)
    local size_err = event_bounds.check(events)
    if size_err then return nil, size_err end
    if reserve then
        local reserved, err = reserve()
        if err then return nil, err end
        if not reserved then return nil, errors.new({ kind = errors.CONFLICT, message = "projection moved",
            details = { reason = "head_mismatch" } }) end
    end
    local result, err = client:append_events({ thread_id = thread_id, events = events, expect = expect })
    if err then return nil, err end
    local max_seq = result and narrow.int(result.max_seq)
    if not max_seq then
        return nil, errors.new({ kind = errors.INTERNAL, message = "append returned no max_seq", details = { code = "internal" } })
    end
    return max_seq, nil
end

function M.mismatch(err: error, reason: string): boolean
    if err:kind() ~= errors.CONFLICT then return false end
    return (err:details() or {}).reason == reason
end

function M.create(client: types.ThreadsClient, request: { [string]: unknown }): (boolean?, error?)
    local created, err = client:create(request)
    if err then return nil, err end
    return created ~= nil, nil
end

function M.ensure(client: types.ThreadsClient, request: { [string]: unknown }): (boolean?, error?)
    local result, err = client:ensure_thread(request)
    if err then return nil, err end
    if not result then return nil, failure.corrupt("thread ensure returned no result") end
    return true, nil
end

function M.register_projection(client: types.ThreadsClient, request: types.ProjectionRegistration): (boolean?, error?)
    local result, err = client:register_projection(request)
    if err then return nil, err end
    if not result then return nil, failure.corrupt("projection registration returned no result") end
    return true, nil
end

function M.remove_projection(client: types.ThreadsClient, thread_id: string, projection_id: string): (boolean?, error?)
    local result, err = client:remove_projection({ thread_id = thread_id, projection_id = projection_id })
    if err then return nil, err end
    if not result then return nil, failure.corrupt("projection removal returned no result") end
    return true, nil
end

function M.retire_subjects(client: types.ThreadsClient, thread_id: string, subjects: { string }): (integer?, error?)
    local result, err = client:retire_subjects({ thread_id = thread_id, subjects = subjects })
    if err then return nil, err end
    if not result then return nil, failure.corrupt("subject retirement returned no result") end
    return result.retired, nil
end

return M
