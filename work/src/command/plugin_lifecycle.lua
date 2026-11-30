-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local attachments = require("attachments")
local catalog = require("catalog")
local component = require("component")
local consts = require("consts")
local database = require("database")
local defaults = require("defaults")
local json = require("json")
local jobs = require("jobs")
local logger = require("logger")
local local_types = require("local_types")
local plugin_call = require("plugin_call")
local plugin_rows = require("plugin_rows")
local plugins = require("plugins")
local read_threads = require("read_threads")
local threads = require("threads")
local types = require("types")
local uuid = require("uuid")
local values = require("values")
local M = {}

local function checkpoint(board_id: string, row: types.PluginState, phase: types.PluginPhase): error?
    local _, err = database.with_db(function(db) return plugin_rows.phase(db, board_id, row, phase) end)
    if not err then row.phase = phase end
    return err
end


function M.reconcile(board_id: string): error?
    local rows, err = database.with_db(function(db) return plugin_rows.list(db, board_id, "active") end)
    if err or not rows then return err end
    local changed: { { row: types.PluginState, digest: string, lifecycle: types.PluginLifecycle } } = {}
    for _, row in ipairs(rows) do
        local plugin, describe_err = catalog.load(row.plugin)
        local digest = plugin and plugin.described_digest
        local previous_failure = row.lifecycle.error and row.lifecycle.error.source == "describe"
        if describe_err and describe_err:kind() ~= errors.INVALID then
            local failure = plugins.failure(describe_err)
            failure.source = "describe"
            if not values.equal(row.lifecycle.error, failure) then
                changed[#changed + 1] = { row = row, digest = row.described_digest, lifecycle = { state = "failed", error = failure } }
            end
        elseif digest and (previous_failure or (digest ~= row.described_digest and
            (row.described_digest ~= "" or row.lifecycle.state ~= "pending"))) then
            changed[#changed + 1] = { row = row, digest = digest, lifecycle = { state = "pending" } }
        end
    end
    if #changed == 0 then return nil end
    local token, token_err = uuid.v4()
    if token_err or not token then return token_err end
    local job, refresh_err = database.with_tx(function(tx, dialect)
        local updated = false
        for _, entry in ipairs(changed) do
            local enrolled, err = plugin_rows.refresh(tx, board_id, entry.row, entry.digest, token, entry.lifecycle)
            if err then return nil, err end
            updated = updated or (enrolled == true and entry.lifecycle.state == "pending")
        end
        if updated then return plugin_rows.enroll(tx, dialect, board_id) end
        return nil, nil
    end)
    if refresh_err then return refresh_err end
    if job then
        local _, wake_err = jobs.nudge_workers()
        if wake_err then logger:warn("Work plugin job wake failed", { board_id = board_id, error = tostring(wake_err) }) end
    end
    return nil
end

function M.converge(board_id: string, row: types.PluginState, settings: types.OperationalLimits): (boolean?, error?)
    local projections: { types.PluginProjection } = {}
    local config: types.JsonObject? = nil
    local manifest: string?
    local actor: string?
    if row.active then
        local plugin, err = catalog.load(row.plugin)
        if err or not plugin then return nil, err end
        if plugin.described_digest and row.described_digest ~= plugin.described_digest then
            row.described_digest = plugin.described_digest
            row.progress = {}
        end
        local effective, cerr = catalog.effective(plugin, defaults.namespace, row.config)
        if cerr or not effective then return nil, cerr end
        config, projections = effective, plugin.projections
        manifest, actor = plugin.manifest, plugin.attachment_actor
    end
    local client, err = read_threads.open()
    if err or not client then return nil, err end
    local progress = row.progress
    if not progress.scanned then
        local expected: { [string]: boolean } = {}
        for _, p in ipairs(projections) do expected[p.kind] = true end
        local raw, lerr = client:list_projections({ thread_id = board_id, limit = settings.plugin_discovery_batch, projections_cursor = progress.projection_after })
        if lerr then return nil, lerr end
        local page = raw :: local_types.PluginProjectionPage
        for _, p in ipairs(page.projections) do
            if p.projection_key == consts.PLUGIN_PROJECTION_KEY_PREFIX .. row.plugin and not expected[p.kind] then
                local _, rerr = client:remove_projection({ thread_id = board_id, projection_id = p.id })
                if rerr then return nil, rerr end
            end
        end
        progress.projection_after = page.projections_has_more and page.projections_cursor or nil
        if page.projections_has_more then return false, nil end
        progress.scanned = true
    end
    if not row.active then
        local rerr = attachments.remove(board_id, row, function(): error?
            local binding, berr = plugin_call.open(row.plugin)
            local code = berr and (berr:details() or {}).code
            if code == "unknown_plugin" or code == "plugin_not_admitted" then
                return errors.new({ kind = errors.UNAVAILABLE, retryable = true,
                    message = "Restore the plugin before removing its attachment.",
                    details = { code = "plugin_cleanup_unavailable", plugin = row.plugin }, cause = berr })
            end
            if berr or not binding then return berr end
            if row.phase == "detached" then return nil end
            local accepted, derr = binding:detached({ board_id = board_id, attachment_id = row.attachment_id })
            if derr then return derr end
            if not accepted then
                return errors.new({ kind = errors.CONFLICT, message = "Plugin refused to detach.", details = { code = "plugin_detach_failed" } })
            end
            return checkpoint(board_id, row, "detached")
        end)
        return rerr == nil, rerr
    end
    local aerr = attachments.ensure(board_id, row, manifest, actor)
    if aerr then return nil, aerr end
    if row.phase == "new" then
        local binding, berr = plugin_call.open(row.plugin)
        if berr or not binding then return nil, berr end
        local accepted, derr = binding:attached({ board_id = board_id, attachment_id = row.attachment_id,
            config = config or table.create(0, 1) })
        if derr then return nil, derr end
        if not accepted then
            return nil, errors.new({ kind = errors.CONFLICT, message = "Plugin refused to attach.", details = { code = "plugin_attach_failed" } })
        end
        local perr = checkpoint(board_id, row, "attached")
        if perr then return nil, perr end
    end
    local first = (progress.registered or 0) + 1
    for index = first, math.min(#projections, first + settings.plugin_projection_batch - 1) do
        local p = projections[index]
        local mode = p.input == "state" and "cursor_only" or "prefetch_events"
        local previous: local_types.PluginProjectionConfig? = nil
        local worker: string? = nil
        local subscriptions: { { type: string } }? = nil
        local parked = false
        local raw, perr = client:get_projection_cursor({ thread_id = board_id, kind = p.kind, projection_key = consts.PLUGIN_PROJECTION_KEY_PREFIX .. row.plugin })
        if perr and perr:kind() ~= errors.NOT_FOUND then return nil, perr end
        if raw then
            local pair = raw :: local_types.PluginProjectionRegistration
            parked = pair.cursor.status == "invalid"
            local body = pair.projection.body
            if type(body) == "string" then
                local decoded, jerr = json.decode(body)
                if jerr then return nil, jerr end
                body = decoded
            end
            local definition = body :: local_types.PluginProjectionBody
            previous = definition.worker_config
            worker = definition.meta and definition.meta.worker_ref
            subscriptions = definition.events and definition.events.input
        end
        local changed = previous ~= nil and (not values.equal(previous.config, config) or previous.revision ~= p.revision
            or (p.start_seq ~= nil and p.start_seq ~= previous.start_seq))
        local reset = changed or parked
        if previous and reset and (changed or p.input == "state") and previous.start_seq == row.revision then
            local _, rerr = client:append_events({ writes = { { thread_id = board_id, events = { { type = consts.EVENTS.PLUGIN_REBUILD,
                subject = "plugin:" .. row.plugin, body = { plugin = row.plugin } } } } } })
            return rerr == nil, rerr
        end
        local events: { { type: string } } = {}
        if p.input == "state" then
            for _, event_type in pairs(consts.EVENTS) do events[#events + 1] = { type = event_type } end
        else
            for _, event_type in ipairs(p.events) do events[#events + 1] = { type = event_type } end
        end
        if not previous or reset or previous.input ~= p.input or worker ~= "func://" .. p.worker
            or (p.input == "events" and not values.equal(subscriptions, events)) then
            local start_seq = previous and not reset and previous.start_seq or p.start_seq or row.revision
            if previous and parked and not changed and p.input == "events" then start_seq = previous.start_seq end
            local _, rerr = client:register_projection({ thread_id = board_id, kind = p.kind, projection_key = consts.PLUGIN_PROJECTION_KEY_PREFIX .. row.plugin,
                worker_ref = "func://" .. p.worker, worker_input_mode = mode,
                events = { input = events }, start_seq = start_seq - 1, reset = reset,
                worker_config = { plugin = row.plugin, board_id = board_id, attachment_id = row.attachment_id, config = config,
                    input = p.input, revision = p.revision, start_seq = start_seq } })
            if rerr then
                if p.input == "events" and rerr:kind() == errors.CONFLICT then
                    -- Core checks retention atomically when it installs the cursor. Read the floor only to describe a refusal.
                    local boundary, berr = client:prune_boundary({ thread_id = board_id })
                    if berr then return nil, berr end
                    if boundary and start_seq <= boundary.max_pruned_seq then
                        return nil, errors.new({ kind = errors.CONFLICT, message = "event projection start is below retained history",
                            details = { code = "plugin_projection_gap", floor = boundary.max_pruned_seq + 1 } })
                    end
                end
                return nil, rerr
            end
        end
        progress.registered = index
    end
    return (progress.registered or 0) >= #projections, nil
end

function M.rebuild(request: local_types.PluginRebuild): ({ seq: integer? }?, error?)
    local board_id = request.board_id
    local _, aerr = component.validate_access(board_id, component.ACCESS.ADMIN)
    if aerr then return nil, aerr end
    local client, err = read_threads.open()
    if err or not client then return nil, err end
    local subject = "plugin:" .. request.plugin
    local seq, serr = threads.append(client, board_id, { { group = subject, ops = {}, caller_expect = true,
        expect_subject = "schema", expect_version = request.schema_version, events = { {
            type = consts.EVENTS.PLUGIN_REBUILD, subject = subject, trace_context = request.trace_context,
            body = { plugin = request.plugin },
        } } } })
    if serr then return nil, serr end
    return { seq = seq }, nil
end

return M
