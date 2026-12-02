-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Job status records retain the failure the worker returns to Jobs.
local time = require("time")
local job_repo = require("job_repo")
local database = require("database")
local clock = require("clock")
local funcs = require("funcs")
local logger = require("logger")
local error_envelope = require("error_envelope")

local M = {}
function M.publish(board_id: string)
    local _, err = funcs.call("kickside.work.command:publish_meta", { thread_id = board_id })
    if err then logger:warn("Work board metadata publication failed", { board_id = board_id, error = tostring(err) }) end
end

function M.status(board_id: string, job_id: string, status: string, message: string?): error?
    local at = status == "failed" and clock.timestamp(time.now()) or nil
    local _, err = database.with_db(function(db) return job_repo.record(db, board_id, job_id, status, message, at) end)
    if not err then M.publish(board_id) end
    return err
end

function M.record(board_id: string, job_id: string, err: error): error
    local record_err = M.status(board_id, job_id, "failed", tostring(err))
    if record_err then
        return error_envelope.wrap_secondary(record_err, err, "job failure record failed")
    end
    return err
end
return M
