-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local event_bounds = require("event_bounds")
local failure = require("failure")
local catalog_repo = require("catalog_repo")
local derived_repo = require("derived_repo")
local product_repo = require("product_repo")
local schema = require("schema")
local declaration = require("declaration")
local links = require("links")
local plugins = require("plugins")
local schemas = require("schemas")
local type_entries = require("type_entries")
local plugin_config = require("plugin_config")
local attachments = require("attachments")
local terms = require("terms")
local values = require("values")
local types = require("types")
local persist_types = require("persist_types")
local changes_of = require("changes")

local M = {}
local EV = consts.EVENTS
local invalid = failure.invalid

function M.require_generation(expected: integer?, generation: integer): error?
    if expected ~= nil and expected ~= generation then
        return errors.new({ kind = errors.CONFLICT, message = "schema generation changed",
            details = { code = "schema_generation_conflict", expected_generation = expected, generation = generation } })
    end
    return nil
end

type SchemaPlan = { generation: integer, class: string, changes: { types.SchemaChange }, refused: { types.SchemaChange },
    event: types.Event? }

-- Index checks reuse counts after classification rules out representation changes.
local function incompatible_index(previous: types.Compiled, compiled: types.Compiled,
    usage: { [integer]: types.AttributeUsage }): types.SchemaChange?
    local by_id = previous.by_id or {}
    local refused: types.Attribute? = nil
    local count = 0
    for _, attr in pairs(compiled.attributes) do
        local before, used = by_id[attr.id], usage[attr.id]
        if before and used and before.index ~= attr.index and (attr.index == "key" or attr.index == "number") then
            local violations = attr.index == "number" and attr.cardinality == "one" and used.order_violations or used.key_violations
            if violations > 0 and (not refused or attr.id < refused.id) then
                refused, count = attr, violations
            end
        end
    end
    if refused then
        return { code = refused.code, class = "refused",
            what = "incompatible stored values for the " .. refused.index .. " index in " .. count .. " live product(s)" }
    end
    return nil
end

local function plan_schema(db: persist_types.Executor, catalog: types.Catalog?, catalog_id: string, request: types.SchemaRequest): (SchemaPlan?, error?)
    local generation = catalog and catalog.generation or 0
    local conflict = M.require_generation(request.expected_generation, generation)
    if conflict then return nil, conflict end
    local prev = catalog and catalog.compiled or nil
    local prev_declaration: types.Declaration? = nil
    if catalog then
        local stored, derr = catalog_repo.declaration(db, catalog_id, generation)
        if derr then return nil, derr end
        prev_declaration = stored
    end
    local shape_err = declaration.check_shape(request.declaration)
    if shape_err then return nil, shape_err end
    local configs: { [string]: types.JsonObject } = {}
    local incoming, rerr = declaration.resolve_plugins(request.declaration, prev_declaration,
        function(id: string, _entry: types.PluginEntry, held: types.PluginEntry?): (types.PluginSchema?, error?)
            local plugin, load_err = plugins.load(id)
            if load_err or not plugin then return nil, load_err end
            if not plugin.schema then return nil, nil end
            local config: types.JsonObject = {}
            if plugin.schema.provider then
                local intent = catalog and catalog.plugin_state[id]
                local own = request.plugin_configs and request.plugin_configs[id] or (intent and intent.config)
                local effective, config_err = plugin_config.effective(plugin, catalog_id, own)
                if config_err then return nil, errors.wrap(config_err, "plugin " .. id .. " effective config") end
                if not effective then return nil, failure.corrupt("plugin has no effective config") end
                config = effective
                if not held then configs[id] = effective end
            end
            return schemas.resolve(plugin, { catalog_id = catalog_id, config = config, current = held and held.schema or nil })
        end)
    if rerr or not incoming then return nil, rerr end
    local effective, merr = declaration.merge(prev_declaration, incoming)
    if merr or not effective then return nil, merr end
    local discovered: plugins.Seams?
    local function discover(): (plugins.Seams?, error?)
        if discovered then return discovered, nil end
        local err: error?
        discovered, err = plugins.seams()
        return discovered, err
    end
    local next_compiled, cerr = schema.compile(prev, effective, {
        type_of = function(id: string): (types.TypeMeta?, error?)
            if id:find("^kickside%.pim%.types:") then return type_entries.load(id) end
            local seams, err = discover()
            if not seams then return nil, err end
            local claim, conflict = plugins.seam(seams, id)
            return claim and claim.attribute, conflict
        end,
        check_revision = function(id: string): (integer?, error?)
            local seams, err = discover()
            if not seams then return nil, err end
            local claim, conflict = plugins.seam(seams, id)
            return claim and claim.check and claim.check.revision, conflict
        end,
        link_kind = function(kind: string): (boolean, error?)
            if links.BUILT_INS[kind] then return true, nil end
            local seams, err = discover()
            if not seams then return false, err end
            local claim, conflict = plugins.seam(seams, kind)
            return claim ~= nil and claim.link ~= nil, conflict
        end,
        plugin = function(id: string): error?
            local _, err = plugins.load(id)
            return err
        end,
        scope = function(id: string): (boolean, error?)
            local seams, err = discover()
            if not seams then return false, err end
            local claim, conflict = plugins.seam(seams, id)
            return claim ~= nil and claim.scope ~= nil, conflict
        end,
    })
    if cerr or not next_compiled then return nil, cerr end
    local aerr = plugins.admit(next_compiled, prev, discovered)
    if aerr then return nil, aerr end
    if catalog then
        for id, intent in pairs(catalog.plugin_state) do
            if intent.active and intent.attachment_id and not next_compiled.plugins[id] then
                local cleanup_err = attachments.check_cleanup(intent.attachment_id)
                if cleanup_err then return nil, cleanup_err end
            end
        end
    end
    if prev then
        local herr = terms.check_hierarchy_change(db, catalog_id, prev.vocabularies, next_compiled.vocabularies)
        if herr then return nil, herr end
    end
    local compiled: types.Compiled = next_compiled
    for id, own in pairs(request.plugin_configs or {}) do
        if not next_compiled.plugins[id] or (prev and prev.plugins[id]) then
            return nil, invalid("plugin_configs names an activating plugin", { code = "plugin_config_invalid", plugin = id })
        end
    end
    for id in pairs(next_compiled.plugins) do
        if not configs[id] and (not prev or not prev.plugins[id]) then
            local plugin, lerr = plugins.load(id)
            if lerr or not plugin then return nil, lerr end
            local config, eerr = plugin_config.effective(plugin, catalog_id, request.plugin_configs and request.plugin_configs[id])
            if eerr or not config then return nil, eerr end
            configs[id] = config
        end
    end
    declaration.stamp(effective, compiled)
    if prev and prev_declaration and prev.digest == compiled.digest and values.equal(prev_declaration, effective) then
        return { generation = generation, class = "unchanged", changes = {}, refused = {} }, nil
    end
    local usage: { [integer]: types.AttributeUsage } = {}
    if catalog then
        local used, uerr = derived_repo.usage(db, catalog_id)
        if uerr or not used then return nil, uerr end
        usage = used
    end
    local product_usage: { [integer]: integer } = {}
    for id, used in pairs(usage) do product_usage[id] = used.products end
    local populated = catalog ~= nil and catalog.product_count > 0
    local family_occupied: { [string]: boolean } = {}
    if populated and prev then
        for code in pairs(prev.families) do
            if changes_of.family_needs_occupancy(prev, compiled, code, product_usage) then
                local occupied, ferr = product_repo.family_occupied(db, catalog_id, code)
                if ferr then return nil, ferr end
                family_occupied[code] = occupied
            end
        end
    end
    local changes = changes_of.changes(prev, compiled,
        { usage = product_usage, family_occupied = family_occupied, populated = populated }, prev_declaration, effective)
    if prev and changes_of.highest(changes) ~= "refused" then
        local refusal = incompatible_index(prev, compiled, usage)
        if refusal then changes[#changes + 1] = refusal end
    end
    local refused: { types.SchemaChange } = {}
    for _, c in ipairs(changes) do if c.class == "refused" then refused[#refused + 1] = c end end
    local plan: SchemaPlan = { generation = generation + 1,
        class = #refused > 0 and "refused" or changes_of.classify(prev, compiled, changes), changes = changes, refused = refused }
    if #refused == 0 then
        local body: types.SchemaBody = { generation = plan.generation, declaration = effective, compiled = compiled,
            class = plan.class, changes = changes, plugin_configs = next(configs) ~= nil and configs or nil }
        local size_err = event_bounds.schema(body)
        if size_err then return nil, size_err end
        plan.event = { type = EV.SCHEMA_APPLIED, subject = "schema", body = body }
    end
    return plan, nil
end

local MIGRATION = "add a new attribute, copy values to it with apply commands, remove the old attribute, then rename the new one by id"

function M.preview(db: persist_types.Executor, catalog: types.Catalog, catalog_id: string, request: types.SchemaRequest): (types.SchemaPlanResult?, error?)
    local plan, err = plan_schema(db, catalog, catalog_id, request)
    if err or not plan then return nil, err end
    return { generation = plan.generation, class = plan.class, changes = plan.changes, refused = plan.refused,
        migration = #plan.refused > 0 and MIGRATION or nil }, nil
end

function M.apply(db: persist_types.Executor, catalog: types.Catalog?, catalog_id: string, request: types.SchemaRequest): (types.Plan?, error?)
    local plan, err = plan_schema(db, catalog, catalog_id, request)
    if err or not plan then return nil, err end
    if #plan.refused > 0 then
        return nil, invalid("schema change requires migrating stored values", { code = "migration_required",
            changes = plan.refused :: { types.JsonObject }, migration = MIGRATION })
    end
    local result: types.SchemaResult = { generation = plan.generation, class = plan.class, changes = plan.changes }
    return { result = result, events = plan.event and { plan.event } or {} }, nil
end

return M
