-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The lifecycle job converges current intent independently for each plugin.
local threads = require("threads")
local read_threads = require("read_threads")
local plugins = require("plugins")
local plugin_shape = require("plugin_shape")
local lifecycle_calls = require("lifecycle_calls")
local attachments = require("attachments")
local database = require("database")
local catalog_repo = require("catalog_repo")
local types = require("types")
local persist_types = require("persist_types")
local component = require("component")
local jobs = require("jobs")
local values = require("values")
local json = require("json")
local consts = require("consts")
local failure = require("failure")
local logger = require("logger"):named("kickside.pim.command.plugin_lifecycle")
local M = {}
local PREFIX = "kickside.pim.plugin:"
local CLEANUP_UNAVAILABLE = "plugin_cleanup_unavailable"
type Revisions = { [string]: integer }
type Rebuild = (string, string, integer, boolean, Revisions?) -> (types.CommandResult?, error?)
M.Rebuild = Rebuild

local function job_params(catalog_id: string): table
    return { namespace = "pim", scope = "plugins", key = catalog_id,
        owner_locator = { kind = "component", id = catalog_id }, slot = true, demand = true,
        job_type = "kickside.pim.jobs:plugins", immutable_payload = { catalog_id = catalog_id } }
end

function M.stale(catalog: types.CatalogState): error?
    for id, intent in pairs(catalog.plugin_state) do
        local stale = false
        if intent.lifecycle.error and intent.lifecycle.error.code == CLEANUP_UNAVAILABLE then
            local removing = intent.removing or {}
            local attachment_id = removing[#removing] or (not intent.active and intent.attachment_id or nil)
            if attachment_id then
                local present, err = attachments.cleanup_ready(attachment_id, true)
                if err and (err:details() or {}).code ~= CLEANUP_UNAVAILABLE then return err end
                if not err then
                    local binding, open_err = plugins.open(id)
                    if open_err and open_err:kind() ~= errors.INVALID then return open_err end
                    stale = present == false or binding ~= nil
                end
            end
        elseif intent.active and intent.lifecycle.state ~= "pending" then
            local described, err = plugins.load(id)
            if err and err:kind() ~= errors.INVALID then return err end
            stale = described ~= nil and plugin_shape.stale(intent, described)
        end
        if stale then
            local _, err = jobs.enqueue(job_params(catalog.catalog_id))
            return err
        end
    end
    return nil
end

local function converge(catalog_id: string, id: string, intent: types.PluginIntent, plugin: types.Described?,
    revisions: Revisions?, rebuild: Rebuild): (boolean?, error?)
    local client, err = threads.open()
    if err or not client then return nil, err end
    local key = PREFIX .. id
    local page, lerr = read_threads.list_projections(client, catalog_id, intent.projection_after)
    if lerr or not page then return nil, lerr end
    local expected: { [string]: boolean } = {}
    for _, projection in ipairs((plugin and plugin.projections) or {}) do expected[projection.kind] = true end
    for _, projection in ipairs(page.projections) do
        if projection.projection_key == key and (not intent.active or not expected[projection.kind]) then
            local _, rerr = threads.remove_projection(client, catalog_id, projection.id)
            if rerr then return nil, rerr end
        end
    end
    intent.projection_after = page.projections_has_more and page.projections_cursor or nil
    if not intent.active and page.projections_has_more then return false, nil end
    local function detach(attachment_id: string): error?
        return lifecycle_calls.detached(id, catalog_id, attachment_id)
    end
    local removing = intent.removing or {}
    for i = #removing, math.max(1, #removing - 19), -1 do
        local err = attachments.remove(removing[i], detach)
        if err then return nil, err end
        table.remove(removing, i)
    end
    if #removing > 0 then return false, nil end
    if not intent.active then
        local err = intent.attachment_id and attachments.remove(intent.attachment_id, detach)
        return not err, err
    end
    local active = plugin :: types.Described
    local attachment_id, created, aerr = attachments.ensure(catalog_id, id, active.manifest, intent.generation,
        active.attachment, active.title, intent.config, intent.attachment_id)
    if aerr or not attachment_id then return nil, aerr end
    if created or intent.lifecycle.state == "pending" or intent.digest ~= active.digest then
        local err = lifecycle_calls.attached(id, catalog_id, attachment_id, intent)
        if err then return nil, err end
    end

    local checks_changed = revisions ~= nil and intent.check_revisions ~= nil and not values.equal(intent.check_revisions, revisions)
    local floor: integer? = nil
    for _, p in ipairs(active.projections) do
        local inputs: { { type: string } } = {}
        local events = p.events
        if p.input == "state" then
            events = {}
            for _, event_type in pairs(consts.EVENTS) do events[#events + 1] = event_type end
            table.sort(events)
        end
        for _, event_type in ipairs(events) do inputs[#inputs + 1] = { type = event_type } end
        local worker_ref = "func://" .. p.worker
        local pair, perr = read_threads.get_projection_cursor(client, { thread_id = catalog_id, kind = p.kind, projection_key = key })
        if perr and perr:kind() ~= errors.NOT_FOUND then return nil, perr end
        local previous: types.JsonObject? = nil
        local changed = false
        if pair then
            local body: unknown = pair.projection.body
            if type(body) == "string" then
                local decoded, jerr = json.decode(body)
                if jerr then return nil, jerr end
                body = decoded
            end
            local declaration = body :: { worker_config: types.JsonObject, meta: { worker_ref: string }, events: { input: unknown } }
            previous = declaration.worker_config
            changed = previous.revision ~= p.revision or previous.input ~= p.input or declaration.meta.worker_ref ~= worker_ref
                or not values.equal(declaration.events.input, inputs)
        end
        if previous and previous.start_seq == intent.seq and changed then
            local _, err = rebuild(catalog_id, id, intent.seq, true, checks_changed and revisions or nil)
            return false, err
        end
        local reset = previous ~= nil and (previous.start_seq ~= intent.seq or not values.equal(previous.config, intent.config)
            or changed or previous.attachment_id ~= attachment_id)
        if not previous or reset then
            if floor == nil then
                local boundary, berr = read_threads.prune_boundary(client, catalog_id)
                if berr then return nil, berr end
                if boundary == nil then return nil, failure.corrupt("thread prune boundary is missing", "max_pruned_seq") end
                floor = boundary
            end
            if intent.seq <= floor then
                return nil, errors.new({ kind = errors.CONFLICT, retryable = false,
                    message = "Plugin projection history was pruned. Reset the plugin to register at a new catalog event.",
                    details = { code = "plugin_projection_history_pruned", plugin = id, projection = p.kind,
                        start_seq = intent.seq, max_pruned_seq = floor } })
            end
            local _, rerr = threads.register_projection(client, { thread_id = catalog_id, kind = p.kind, projection_key = key,
                worker_ref = worker_ref, worker_input_mode = "prefetch_events", events = { input = inputs }, start_seq = intent.seq - 1, reset = reset,
                worker_config = { attachment_id = attachment_id, plugin = id, config = intent.config, input = p.input, revision = p.revision, start_seq = intent.seq } })
            if rerr then return nil, rerr end
        end
    end
    if checks_changed then
        local _, err = rebuild(catalog_id, id, intent.seq, false, revisions)
        return false, err
    end
    return not page.projections_has_more, nil
end

-- batch spends a bounded plugin budget; a failed declaration preserves its resources.
function M.batch(input: { catalog_id: string }, rebuild: Rebuild): ({ done: boolean }?, error?)
    local _, aerr = component.validate_access(input.catalog_id, component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local db, oerr = database.open()
    if oerr or not db then return nil, oerr end
    local catalog, cerr = catalog_repo.get(db, input.catalog_id)
    cerr = database.release(db, cerr)
    if cerr then return nil, cerr end
    if not catalog then return { done = true }, nil end
    local ids: {string}={}
    local wrapped_pending=false
    for id,intent in pairs(catalog.plugin_state) do
        if intent.lifecycle.state=="pending" or intent.active then
            if id>(catalog.plugin_after or "") then ids[#ids+1]=id
            elseif intent.lifecycle.state=="pending" and (not intent.lifecycle.error or intent.lifecycle.error.code ~= CLEANUP_UNAVAILABLE) then wrapped_pending=true end
        end
    end
    table.sort(ids)
    local pending=#ids>20 or wrapped_pending
    local retry_error: error?=nil
    for i = 1, math.min(#ids, 20) do
        local id = ids[i]
        local intent = catalog.plugin_state[id] :: types.PluginIntent
        local plugin: types.Described?=nil
        local err: error?=nil
        local revisions: Revisions? = nil
        if intent.active then
            plugin, err = plugins.load(id)
            if plugin then
                local _, config_err = plugin_shape.config(plugin, nil, intent.config)
                err = config_err
                revisions = table.create(0, math.max(1, #plugin.checks))
                for _, check in ipairs(plugin.checks) do (revisions :: Revisions)[check.id] = check.revision end
            end
        end
        local complete = false
        if not err then complete, err = converge(input.catalog_id, id, intent, plugin, revisions, rebuild) end
        pending = pending or (not complete and not err)
        local lifecycle: types.PluginLifecycle = { state = complete and "ready" or "pending" }
        if err then
            local retryable=err:retryable()==true or (err:retryable()==nil and (err:kind()==errors.UNAVAILABLE or err:kind()==errors.INTERNAL))
            local issue = plugin_shape.lifecycle_error(err)
            if retryable and issue.code ~= CLEANUP_UNAVAILABLE then retry_error=retry_error or err; pending=true end
            lifecycle = { state = retryable and "pending" or "failed", error = issue }
        end
        local _, serr = database.with_tx("plugin lifecycle", function(tx: persist_types.Executor, dialect: string): (boolean?, error?)
            local current, rerr = catalog_repo.get(tx, input.catalog_id, dialect)
            if rerr or not current then return nil, rerr end
            local state = current.plugin_state[id]
            if state and state.seq == intent.seq then
                local before=values.canonical(current.plugin_state)
                state.projection_after = intent.projection_after
                state.removing = intent.removing
                if not intent.active and complete and not err then current.plugin_state[id] = nil
                else
                    state.lifecycle = lifecycle
                    if lifecycle.state ~= "pending" then state.digest = plugin and plugin.digest end
                    if complete then state.check_revisions = revisions end
                end
                local encoded=values.canonical(current.plugin_state)
                if encoded~=before then
                    local _, uerr = catalog_repo.set_plugin_state(tx, input.catalog_id, current.plugin_state)
                    if uerr then return nil, uerr end
                end
            end
            return true, nil
        end)
        if serr then return nil, serr end
    end
    local after=#ids>20 and ids[20] or ""
    if after~=(catalog.plugin_after or "") then
        local _,aerr=database.with_tx("plugin scan position",function(tx: persist_types.Executor,_dialect: string): (boolean?,error?)
            return catalog_repo.set_plugin_after(tx, input.catalog_id, after)
        end)
        if aerr then return nil,aerr end
    end
    if retry_error then return nil,retry_error end
    return { done = not pending }, nil
end

-- run demands convergence of stored intent without changing membership or config.
function M.demand(input: { catalog_id: string }): (boolean?, error?)
    local _, aerr = component.validate_access(input.catalog_id, component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    local job_id, err = database.with_tx("plugin demand", function(tx: persist_types.Executor, dialect: string): (string?, error?)
        local catalog, cerr = catalog_repo.get(tx, input.catalog_id, dialect)
        if cerr or not catalog then return nil, cerr end
        local before=values.canonical(catalog.plugin_state)
        for _, state in pairs(catalog.plugin_state) do state.lifecycle = { state = "pending" } end
        local encoded=values.canonical(catalog.plugin_state)
        if encoded~=before then
            local _, uerr = catalog_repo.set_plugin_state(tx, input.catalog_id, catalog.plugin_state)
            if uerr then return nil, uerr end
        end
        local job, enqueue_err = jobs.enqueue_tx(tx :: persist_types.Transaction, dialect, job_params(input.catalog_id))
        if enqueue_err or not job then return nil, enqueue_err end
        return job.id :: string, nil
    end)
    if err or not job_id then return nil, err end
    local result, wake_err = jobs.wake_job(job_id, { control = true, ensure_due = true })
    if wake_err or not result then
        logger:warn("plugin job wake failed", { catalog_id = input.catalog_id, job_id = job_id,
            error = wake_err and tostring(wake_err) or "missing result" })
    end
    return true, nil
end
return M
