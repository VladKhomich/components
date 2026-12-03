-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Job status records retain the failure the worker returns to Jobs.
local time = require("time")
local job_repo = require("job_repo")
local database = require("database")
local clock = require("clock")
local funcs = require("funcs")
local error_envelope = require("error_envelope")

local M = {}
function M.publish(board_id: string): error?
    local _, err = funcs.call("kickside.work.command:publish_meta", { thread_id = board_id })
    return err
end

function M.rebuild_pending(board_id: string, kind: string): (boolean?, error?)
    return database.with_db(function(db): (boolean?, error?)
        local pending, err = job_repo.state(db, board_id, kind, true)
        if err then return nil, err end
        return pending ~= nil and pending[1] ~= nil, nil
    end)
end

function M.status(board_id: string, job_id: string, status: string, message: string?): error?
    local at = status == "failed" and clock.timestamp(time.now()) or nil
    local _, err = database.with_db(function(db) return job_repo.record(db, board_id, job_id, status, message, at) end)
    if err then return err end
    return M.publish(board_id)
end

function M.record(board_id: string, job_id: string, kind: string, err: error): error
    local record_err: error?
    if kind == "reindex" or kind == "recompute" then
        local pending
        pending, record_err = M.rebuild_pending(board_id, kind)
        if not record_err and not pending then return err end
    end
    record_err = record_err or M.status(board_id, job_id, "failed", err:message())
    if record_err then
        return error_envelope.wrap_secondary(record_err, err, "job failure record failed")
    end
    return err
end
return M
