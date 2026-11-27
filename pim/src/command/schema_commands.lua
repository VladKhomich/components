-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_repo = require("catalog_repo")
local component = require("component")
local consts = require("consts")
local database = require("database")
local failure = require("failure")
local jobs = require("jobs")
local persist_types = require("persist_types")
local plugins = require("plugins")
local plugin_config = require("plugin_config")
local schema_plan = require("schema_plan")
local types = require("types")
local values = require("values")
local writer = require("writer")

local M = {}
local EV = consts.EVENTS

-- Creation prepares generation one before reserving or registering its component.
function M.prepare_initial_schema(catalog_id: string, request: types.SchemaRequest): (types.Plan?, error?)
    return database.with_db(function(db: persist_types.Executor): (types.Plan?, error?)
        return schema_plan.apply(db, nil, catalog_id, request)
    end)
end

-- plan_schema(catalog_id, { declaration, expected_generation? }) classifies a
-- declaration; apply_schema applies it. Needs ADMIN.
function M.plan_schema(catalog_id: string, request: types.SchemaRequest): (types.SchemaPlanResult?, error?)
    local access_err = writer.require_access(catalog_id, component.ACCESS.ADMIN)
    if access_err then return nil, access_err end
    return database.with_db(function(db: persist_types.Executor): (types.SchemaPlanResult?, error?)
        local catalog, err = catalog_repo.get(db, catalog_id)
        if err then return nil, err end
        if not catalog then return nil, failure.catalog_not_initialized() end
        return schema_plan.preview(db, catalog, catalog_id, request)
    end)
end

-- apply_schema(catalog_id, { declaration, expected_generation?, idempotency? })
-- The declaration is merged into the active one: named entries replace theirs,
-- omitted entries stay, and declaration.remove destroys.
function M.apply_schema(catalog_id: string, request: types.SchemaRequest): (types.SchemaResult?, error?)
    local access_err = writer.require_access(catalog_id, component.ACCESS.ADMIN)
    if access_err then return nil, access_err end
    local out, err = writer.run(catalog_id, request.idempotency, { op = "apply_schema", declaration = request.declaration, expected_generation = request.expected_generation, plugin_configs = request.plugin_configs }, request.trace_context,
        function(db: persist_types.Executor, catalog: types.CatalogState): (types.Plan?, error?)
            return schema_plan.apply(db, catalog, catalog_id, request)
        end)
    if err or not out then return nil, err end
    return out :: types.SchemaResult, nil
end

-- configure_plugin records validated attachment configuration at the command head.
function M.configure_plugin(catalog_id: string, request: types.PluginConfigRequest): (types.CommandResult?, error?)
    local access_err = writer.require_access(catalog_id, component.ACCESS.ADMIN)
    if access_err then return nil, access_err end
    return writer.run(catalog_id, nil, request, nil, function(_db: persist_types.Executor, catalog: types.CatalogState, _head: integer): (types.Plan?, error?)
        if not catalog.compiled.plugins[request.plugin] then
            return nil, errors.new({ kind = errors.NOT_FOUND, retryable = false, message = "plugin is inactive", details = { code = "plugin_inactive", plugin = request.plugin } })
        end
        local plugin, lerr = plugins.load(request.plugin)
        if lerr or not plugin then return nil, lerr end
        local config, err = plugin_config.effective(plugin, catalog_id, request.config)
        if err or not config then return nil, err end
        local intent=catalog.plugin_state[request.plugin]
        if not request.reset and intent and values.equal(intent.config,config) then return {result={class="unchanged"},events={}},nil end
        return { result = {}, events = { { type = EV.PLUGIN_CONFIGURED, subject = "plugin:" .. request.plugin,
            body = { plugin = request.plugin, config = config } } } }, nil
    end)
end

function M.rebuild_plugin(catalog_id: string, plugin: string, expected_seq: integer?, projections: boolean?,
    check_revisions: { [string]: integer }?): (types.CommandResult?, error?)
    local aerr = writer.require_access(catalog_id, component.ACCESS.WRITE)
    if aerr then return nil, aerr end
    return writer.run(catalog_id, nil, { plugin = plugin }, nil, function(_db: persist_types.Executor, catalog: types.CatalogState, _head: integer): (types.Plan?, error?)
        local intent = catalog.plugin_state[plugin]
        if expected_seq and (not intent or not intent.active or intent.seq ~= expected_seq) then return { result = {}, events = {} }, nil end
        if not intent or not intent.active then return nil, errors.new({ kind = errors.NOT_FOUND, message = "plugin is inactive", details = { code = "plugin_inactive" } }) end
        return { result = {}, events = { { type = EV.PLUGIN_REBUILD, subject = "plugin:" .. plugin,
            body = { plugin = plugin, checks = check_revisions ~= nil or expected_seq == nil,
                checks_only = projections == false or nil, check_revisions = check_revisions } } } }, nil
    end, nil, nil, expected_seq ~= nil)
end

-- rebuild(catalog_id) wakes the catalog's rebuild slot, parked after a failed
-- run, so it resumes from its cursor. Needs ADMIN.
function M.rebuild(catalog_id: string): (types.RebuildResult?, error?)
    local access_err = writer.require_access(catalog_id, component.ACCESS.ADMIN)
    if access_err then return nil, access_err end
    local catalog,err=database.with_db(function(db): (types.CatalogState?,error?) return catalog_repo.get(db,catalog_id) end)
    if err then return nil,err end
    if not catalog then return nil, failure.catalog_not_initialized() end
    writer.reconcile_plugins(catalog_id, catalog)
    if catalog.rebuild_after == nil or not catalog.rebuild_job then return { rebuilding = false }, nil end
    local _, werr = jobs.wake_job(catalog.rebuild_job :: string, { control = true, ensure_due = true })
    if werr then return nil, errors.wrap(werr, "rebuild wake failed") end
    return { rebuilding = true }, nil
end

return M
