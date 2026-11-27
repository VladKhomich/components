-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local component = require("component")
local failure = require("failure")
local locate = require("locate")
local plugins = require("plugins")
local plugin_shape = require("plugin_shape")
local plugin_projections = require("plugin_projections")
local registry = require("registry")
local database = require("database")
local types = require("types")
local persist_types = require("persist_types")

local M = {}

local function add_plugin_references(catalog_id: string, views: { types.PluginOption }, compiled: types.Compiled): error?
    local refs: { [string]: types.PluginReferences } = {}
    for _, plugin in ipairs(views) do
        if plugin.active and (not plugin.installed or plugin.problem and plugin.problem.code == "plugin_interface_version_unsupported") then
            local reference: types.PluginReferences = { fields = {}, scopes = {}, checks = {}, plugins = {}, shell_bindings = {} }
            refs[plugin.plugin], plugin.references = reference, reference
        end
    end
    if next(refs) == nil then return nil end
    local owners = compiled.seam_owners or {}
    for code, attr in pairs(compiled.attributes) do
        local affected: { [string]: boolean } = {}
        local function mark(owner: string?)
            if owner and refs[owner] then affected[owner] = true end
        end
        local function targets(config: types.AttributeConfig)
            if config.target then mark(owners[config.target]) end
            for _, member in pairs(config.members or {}) do targets(member) end
        end
        mark(compiled.aspects[attr.aspect].plugin)
        mark(owners[attr.type])
        targets(attr.config)
        for owner in pairs(affected) do refs[owner].fields[#refs[owner].fields + 1] = code end
    end
    for scope in pairs(compiled.scopes) do
        local ref = refs[owners[scope]]
        if ref then ref.scopes[#ref.scopes + 1] = scope end
    end
    for family, definition in pairs(compiled.families) do
        for _, check in ipairs(definition.checks) do
            local ref = refs[owners[check.binding]]
            if ref then ref.checks[#ref.checks + 1] = family .. " · " .. check.binding end
        end
    end
    for _, plugin in ipairs(views) do
        for _, required in ipairs(plugin.requires) do
            if plugin.active and refs[required] then refs[required].plugins[#refs[required].plugins + 1] = plugin.plugin end
        end
    end
    local catalog, err = component.query({ component_ids = { catalog_id }, access_mask = component.ACCESS.READ, include = { meta = true }, limit = 1 })
    if err then return err end
    local row = catalog and catalog[1]
    local binding = row and row.meta and row.meta.pim_ui_app
    if type(binding) == "string" then
        local owner = owners[binding]
        if owner and refs[owner] then refs[owner].shell_bindings[1] = binding end
    end
    for _, ref in pairs(refs) do
        table.sort(ref.fields)
        table.sort(ref.scopes)
        table.sort(ref.checks)
        table.sort(ref.plugins)
    end
    return nil
end

function M.list(catalog_id: string, states: { [string]: types.PluginIntent }, compiled: types.Compiled,
    descriptions: { types.PluginDiscovery }?): ({ types.PluginOption }?, error?)
    local discovered, err = descriptions, nil
    if not discovered then discovered, err = plugins.list() end
    if err or not discovered then return nil, err end
    local views: { types.PluginOption } = {}
    local seen: { [string]: boolean } = {}
    for _, entry in ipairs(discovered) do seen[entry.id] = true end
    for id in pairs(compiled.plugins) do
        if not seen[id] then
            discovered[#discovered + 1] = { id = id, problem = failure.invalid("unknown plugin " .. id, { code = "unknown_plugin" }) }
            seen[id] = true
        end
    end
    for id, state in pairs(states) do
        if not state.active and not seen[id] then
            discovered[#discovered + 1] = { id = id, problem = failure.invalid("unknown plugin " .. id, { code = "unknown_plugin" }) }
        end
    end
    for _, entry in ipairs(discovered) do
        local id, plugin, problem = entry.id, entry.described, entry.problem
        local active = compiled.plugins[id] ~= nil
        local state = states[id]
        if state and state.active and not active then state = nil end
        local details = problem and problem:details() or {}
        local installed = details.code ~= "plugin_not_admitted" and details.code ~= "unknown_plugin"
        if installed or active or state then
            local lifecycle: types.PluginLifecycle = { state = active and "pending" or "ready" }
            if state then lifecycle = state.lifecycle end
            local view: types.PluginOption = { plugin = id, installed = installed, active = active, requires = {}, tools = {}, placements = {},
                lifecycle = lifecycle,
                attachment_id = state and state.attachment_id, config = state and state.config, projections = {}, config_schema = {} }
            if plugin then
                view.interface_version = plugin.interface_version
                view.title, view.description, view.icon, view.category = plugin.title, plugin.description, plugin.icon, plugin.category
                view.requires, view.config_schema = plugin.requires, plugin.config_schema
                if active then view.placements = plugin.placements end
                for _, tool in ipairs(plugin.tools) do view.tools[#view.tools + 1] = tool.id end
                if state and active then
                    local _, config_err = plugin_shape.config(plugin, nil, state.config)
                    problem = config_err
                    if not problem then
                        if plugin_shape.stale(state, plugin) then view.lifecycle = { state = "stale" } end
                        local live, perr = plugin_projections.states(catalog_id, plugin, state)
                        if perr then return nil, perr end
                        view.projections = live or {}
                    end
                end
            end
            if problem then
                details = problem:details() or {}
                view.problem = { code = details.code :: string, message = tostring(problem), field = details.field :: string? }
                if active and (not state or state.active) then view.lifecycle = { state = "failed", error = plugin_shape.lifecycle_error(problem) } end
            end
            views[#views + 1] = view
        end
    end
    table.sort(views, function(a: types.PluginOption, b: types.PluginOption): boolean return a.plugin < b.plugin end)
    local by_attachment: { [string]: types.PluginOption } = {}
    local attachment_ids: { string } = {}
    for _, view in ipairs(views) do
        local id = view.attachment_id
        if view.active and not view.installed and id then
            by_attachment[id] = view
            attachment_ids[#attachment_ids + 1] = id
        end
    end
    -- The readable catalog's own attachment retains the package title after
    -- uninstall. Only fetch metadata for the exact attachments missing titles.
    for start = 1, #attachment_ids, 100 do
        local ids: { string } = {}
        for i = start, math.min(start + 99, #attachment_ids) do ids[#ids + 1] = attachment_ids[i] end
        local rows, title_err = component.query({ component_ids = ids, access_mask = component.ACCESS.READ, include = { meta = true }, limit = #ids })
        if title_err then return nil, title_err end
        for _, row in ipairs(rows or {}) do
            local title = row.meta and row.meta.title
            if type(title) == "string" and title ~= "" then by_attachment[row.component_id].title = title end
        end
    end
    local refs_err = add_plugin_references(catalog_id, views, compiled)
    if refs_err then return nil, refs_err end
    return views, nil
end
function M.context(catalog_id: string, plugin: string): (types.PluginContext?, error?)
    local _, access_err = access.reader(catalog_id)
    if access_err then return nil, access_err end
    local state, _, err = database.with_snapshot(catalog_id, function(_tx: persist_types.Executor, catalog: types.CatalogState, _dialect: string): (types.PluginIntent?, error?)
        if not catalog.compiled.plugins[plugin] then
            return nil, errors.new({ kind = errors.NOT_FOUND, retryable = false, message = "plugin is inactive",
                details = { code = "plugin_inactive", plugin = plugin } })
        end
        local intent = catalog.plugin_state[plugin]
        if not intent then return nil, failure.corrupt("active plugin has no lifecycle intent", "plugin_state") end
        return intent, nil
    end)
    if err or not state then return nil, err end
    local declaration, derr = plugins.load(plugin)
    if derr or not declaration then return nil, derr end
    local _, cerr = plugin_shape.config(declaration, nil, state.config)
    if cerr then return nil, cerr end
    local projections, perr = plugin_projections.states(catalog_id, declaration, state)
    if perr then return nil, perr end
    local binding, berr = registry.get("kickside.pim.binding:catalog")
    if berr then return nil, berr end
    local retention = (binding :: { meta: { retention: { event_days: integer } } }).meta.retention
    local lifecycle = state.lifecycle
    if plugin_shape.stale(state, declaration) then lifecycle = { state = "stale" } end
    return { attachment_id = state.attachment_id, config = state.config, lifecycle = lifecycle,
        projections = projections or {}, retention = { event_days = retention.event_days } }, nil
end

function M.tools(catalog_id: string?, read_only: boolean): ({ tools: { { id: string } } }?, error?)
    local intents: { [string]: types.PluginIntent } = {}
    local membership: { [string]: types.PluginEntry }? = nil
    if catalog_id ~= nil then
        local id, err = locate.resolve(catalog_id)
        if id and not err then
            local _, access_err = access.reader(id)
            err = access_err
        end
        if err and (err:kind() == errors.PERMISSION_DENIED or err:kind() == errors.NOT_FOUND) then return { tools = {} }, nil end
        if err or not id then return nil, err end
        local _, catalog, snapshot_err = database.with_snapshot(id, function(_tx: persist_types.Executor, _catalog: types.CatalogState, _dialect: string)
            return true, nil
        end)
        if snapshot_err or not catalog then return nil, snapshot_err end
        membership, intents = catalog.compiled.plugins, catalog.plugin_state
    end
    local declarations, err = plugins.list()
    if err or not declarations then return nil, err end
    local ids: { [string]: boolean } = {}
    for _, entry in ipairs(declarations) do
        local plugin = entry.described
        local intent = intents[entry.id]
        if plugin and (not membership or membership[entry.id]) and
            (not intent or plugin_shape.config(plugin, nil, intent.config)) then
            for _, tool in ipairs(plugin.tools) do
                if not read_only or tool.access == "read" then ids[tool.id] = true end
            end
        end
    end
    local sorted: { string } = {}
    for id in pairs(ids) do sorted[#sorted + 1] = id end
    table.sort(sorted)
    local tools: { { id: string } } = {}
    for _, id in ipairs(sorted) do tools[#tools + 1] = { id = id } end
    return { tools = tools }, nil
end

return M
