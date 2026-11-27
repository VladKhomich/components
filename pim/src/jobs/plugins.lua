-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- A leased Jobs slot runs bounded lifecycle batches under the live catalog identity.
local jobs = require("jobs")
local budget = require("budget")
local component = require("component")
local execution_identity = require("execution_identity")
local types = require("types")
local defaults = require("defaults")
local database = require("database")
local plugin_lifecycle = require("plugin_lifecycle")
local catalog_repo = require("catalog_repo")
local maintenance_repo = require("maintenance_repo")
local schema_commands = require("schema_commands")
local uuid = require("uuid")
local logger = require("logger"):named("kickside.pim.jobs.plugins")
local M = {}
type CatalogInput = { catalog_id: string, reconcile: boolean? }
type SweepInput = { sweep: string, after: string }
local RECONCILE = "kickside.pim.jobs:plugins_reconcile"
local PLUGINS = "kickside.pim.jobs:plugins"
local BATCH = "kickside.pim.jobs:plugins_batch"
local PAGE_SIZE = 20

local function identity_for(catalog_id: string): (unknown, error?)
    local context, err = component.get_private_context(catalog_id)
    if err or not context then return nil, err end
    return (context :: types.JsonObject)[execution_identity.CONTEXT_KEY], nil
end

function M.run(input: types.JobInput<CatalogInput>): (types.SelfCompleted | types.JobBatchResult | nil, error?)
    local job, payload = input.job, input.payload
    if not job or not payload then return nil, errors.new({ kind = errors.INVALID, message = "plugin job is malformed", details = { code = "plugin_job_invalid" } }) end
    local deadline, derr = budget.deadline(job.deadline)
    if derr or not deadline then return nil, derr end
    local identity, cerr = identity_for(payload.catalog_id)
    if cerr then return nil, cerr end
    local _, ierr = execution_identity.validate(identity)
    if ierr then return nil, ierr :: error end
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, payload.catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    for _ = 1, operating.job_batches do
        if not budget.enough(deadline, operating.command_deadline_ms) then break end
        local valid, verr = jobs.lease_valid(job.id, budget.lease(job))
        if verr then return nil, verr end
        if not valid then return { self_completed = true }, nil end
        local result, err = execution_identity.run_as(identity, BATCH, payload,
            { deferred_owner = PLUGINS, execution_root = payload.catalog_id })
        if err then return nil, err :: error end
        if (result :: types.JobBatchResult).done then return { done = true }, nil end
    end
    local _, err = jobs.wake_job(job.id, { control = true })
    if err then return nil, err end
    return { done = true }, nil
end

function M.batch(input: CatalogInput): (types.JobBatchResult?, error?)
    if input.reconcile then
        local _, access_err = component.validate_access(input.catalog_id, component.ACCESS.WRITE)
        if access_err then return nil, access_err end
        local catalog, err = database.with_db(function(ex) return catalog_repo.get(ex, input.catalog_id) end)
        if err then return nil, err end
        if catalog then
            local stale_err = plugin_lifecycle.stale(catalog)
            if stale_err then return nil, stale_err end
        end
        return { done = true }, nil
    end
    return plugin_lifecycle.batch(input, schema_commands.rebuild_plugin)
end

local function enqueue_reconcile(sweep: string, after: string): (table?, error?)
    return jobs.enqueue({ namespace = "pim", scope = "plugins_reconcile", key = sweep .. ":" .. after,
        owner_locator = { kind = "installation", id = "kickside.pim" }, job_type = RECONCILE,
        immutable_payload = { sweep = sweep, after = after } })
end

function M.boot(): (table?, error?)
    local sweep, err = uuid.v4()
    if err or not sweep then return nil, err end
    return enqueue_reconcile(sweep, "")
end

function M.reconcile(input: types.JobInput<SweepInput>): (types.JobBatchResult?, error?)
    local job, payload = input.job, input.payload
    if not job or not payload then return nil, errors.new({ kind = errors.INVALID,
        message = "plugin reconcile job is malformed", details = { code = "plugin_job_invalid" } }) end
    local deadline, deadline_err = budget.deadline(job.deadline)
    if deadline_err or not deadline then return nil, deadline_err end
    local ids, read_err = database.with_db(function(ex) return maintenance_repo.plugin_catalogs(ex, payload.after, PAGE_SIZE + 1) end)
    if read_err or not ids then return nil, read_err end
    local after = payload.after
    for i = 1, math.min(#ids, PAGE_SIZE) do
        if not budget.enough(deadline, 1500) then break end
        local id = ids[i]
        local identity, err = identity_for(id)
        if identity and not err then
            local _, run_err = execution_identity.run_as(identity, BATCH, { catalog_id = id, reconcile = true },
                { deferred_owner = RECONCILE, execution_root = id })
            err = run_err :: error?
        end
        if err and err:kind() ~= errors.PERMISSION_DENIED and err:kind() ~= errors.NOT_FOUND then return nil, err end
        if err or not identity then
            logger:warn("plugin reconcile skipped catalog", { catalog_id = id, reason = err and tostring(err) or "execution identity missing" })
        end
        after = id
    end
    if #ids > 0 and after ~= ids[#ids] then
        if after == payload.after then return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
            message = "plugin reconcile page exhausted its deadline", details = { code = "plugin_reconcile_deadline" } }) end
        local _, err = enqueue_reconcile(payload.sweep, after)
        if err then return nil, err end
    end
    return { done = true }, nil
end

return M
