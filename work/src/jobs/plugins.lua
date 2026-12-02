-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local component = require("component")
local clock = require("clock")
local database = require("database")
local deadline = require("deadline")
local jobs = require("jobs")
local limits = require("limits")
local lifecycle_command = require("lifecycle_command")
local plugin_rows = require("plugin_rows")
local plugins = require("plugins")
local types = require("types")
local uuid = require("uuid")
local M = {}

function M.batch(input: { board_id: string }): ({ done: boolean, inspected: integer }?, error?)
    local settings, settings_err = limits.read()
    if settings_err or not settings then return nil, settings_err end
    local _, aerr = component.validate_access(input.board_id, component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local rows, lerr = database.with_db(function(db)
        return plugin_rows.list(db, input.board_id, "pending", settings.plugin_batch + 1)
    end)
    if lerr or not rows then return nil, lerr end
    local inspected = math.min(#rows, settings.plugin_batch)
    local pending = #rows > inspected
    for i = 1, inspected do
        local row = rows[i]
        local complete, err = lifecycle_command.converge(input.board_id, row, settings)
        pending = pending or not complete
        local failure = err and plugins.failure(err)
        local retryable = err ~= nil and err:retryable() == true
        local blocked = not row.active and failure ~= nil and not retryable
        local lifecycle: types.PluginLifecycle = {
            state = complete and "ready" or (failure and row.active and "failed" or "pending"), error = failure,
        }
        local applied_revision = row.applied_revision
        if lifecycle.state ~= "pending" and not retryable then
            row.progress = {}
            applied_revision = row.revision
        end
        local _, ferr = database.with_db(function(db)
            return plugin_rows.finish(db, input.board_id, row, lifecycle, applied_revision, blocked)
        end)
        if ferr then return nil, ferr end
        if err then return nil, err end
    end
    return { done = not pending, inspected = inspected }, nil
end

function M.run(input: { board_id: string }): (boolean?, error?)
    local _, aerr = component.validate_access(input.board_id, component.ACCESS.ADMIN)
    if aerr then return nil, aerr end
    local job_id, err = database.with_tx(function(tx, dialect)
        local _, reset_err = plugin_rows.reset(tx, input.board_id)
        if reset_err then return nil, reset_err end
        return plugin_rows.enroll(tx, dialect, input.board_id)
    end)
    if err then return nil, err end
    if job_id then
        local _, werr = jobs.wake_job(job_id, { control = true, ensure_due = true })
        if werr then return nil, werr end
    end
    return true, nil
end

local function enqueue(sweep: string, after: string): (unknown, error?)
    return jobs.enqueue({ namespace = "kickside.work", scope = "plugins_boot", key = sweep .. ":" .. after,
        owner_locator = { kind = "installation", id = "kickside.work" }, job_type = "kickside.work.jobs:plugins_reconcile",
        immutable_payload = { sweep = sweep, after = after } })
end

function M.boot(): (unknown, error?)
    local sweep, err = uuid.v4()
    if err or not sweep then return nil, err end
    return enqueue(sweep, "")
end

local BOOT_PAGE = 20

function M.reconcile(input: { job: { deadline: string? }?, payload: { sweep: string, after: string }? }): ({ done: boolean }?, error?)
    local payload = input.payload
    if not input.job or not payload then
        return nil, errors.new({ kind = errors.INVALID, message = "Plugin reconcile job is malformed.", details = { code = "plugin_job_invalid" } })
    end
    local bound, berr = deadline.bound(input.job.deadline)
    if berr or not bound then return nil, berr end
    local page, err = database.with_db(function(db) return plugin_rows.boards(db, payload.after, BOOT_PAGE + 1) end)
    if err or not page then return nil, err end
    local after = payload.after
    for i = 1, math.min(BOOT_PAGE, #page) do
        if clock.passed(bound, time.now()) then break end
        local board_id = page[i].board_id :: string
        local reconcile_err = lifecycle_command.reconcile(board_id)
        if reconcile_err then return nil, reconcile_err end
        after = board_id
    end
    if #page > 0 and after ~= page[#page].board_id then
        if after == payload.after then
            return nil, errors.new({ kind = errors.TIMEOUT, retryable = true, message = "Plugin reconcile page exhausted its deadline.", details = { code = "job_deadline" } })
        end
        local _, next_err = enqueue(payload.sweep, after)
        if next_err then return nil, next_err end
    end
    return { done = true }, nil
end
return M
