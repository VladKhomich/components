-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local component = require("component")
local database = require("database")
local jobs = require("jobs")
local limits = require("limits")
local local_types = require("local_types")
local lifecycle_command = require("lifecycle_command")
local plugin_rows = require("plugin_rows")
local plugins = require("plugins")
local types = require("types")
local M = {}

function M.batch(input: { board_id: string }): (local_types.BatchResult?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local _, aerr = component.validate_access(input.board_id, component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local db, oerr = database.open()
    if oerr or not db then return nil, oerr end
    local rows, lerr = plugin_rows.list(db, input.board_id, true, settings.plugin_batch+1)
    local _, rerr = db:release()
    if lerr or rerr then return nil, lerr or rerr end
    local pending = #(rows or {}) > settings.plugin_batch
    for i = 1, math.min(#(rows or {}), settings.plugin_batch) do
        local row = rows[i]
        local complete, err = lifecycle_command.converge(input.board_id, row, settings)
        pending = pending or (not complete and not err)
        local failure = err and plugins.failure(err)
        local blocked = failure ~= nil and failure.code == "plugin_cleanup_unavailable"
        local lifecycle: types.PluginLifecycle = {
            state = complete and "ready" or (failure and not blocked and "failed" or "pending"), error = failure,
        }
        if lifecycle.state ~= "pending" then row.progress = {} end
        local _, ferr = database.with_db(function(db)
            return plugin_rows.finish(db, input.board_id, row, lifecycle, blocked)
        end)
        if ferr then return nil, ferr end
    end
    return { done = not pending, inspected = math.min(#(rows or {}), settings.plugin_batch) }, nil
end

function M.run(input: { board_id: string }): (boolean?, error?)
    local _, aerr = component.validate_access(input.board_id, component.ACCESS.ADMIN)
    if aerr then return nil, aerr end
    local db, oerr = database.open()
    if oerr or not db then return nil, oerr end
    local tx, terr = db:begin()
    if terr or not tx then db:release(); return nil, terr end
    local _, uerr = plugin_rows.reset(tx, input.board_id)
    local job_id, jerr = nil, uerr
    if not jerr then job_id, jerr = plugin_rows.enroll(tx, db:type(), input.board_id) end
    if jerr then tx:rollback(); db:release(); return nil, jerr end
    local _, cerr = tx:commit()
    local _, rerr = db:release()
    if cerr or rerr then return nil, cerr or rerr end
    if job_id then
        local _, werr = jobs.wake_job(job_id, { control = true, ensure_due = true })
        if werr then return nil, werr end
    end
    return true, nil
end
return M
