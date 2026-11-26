-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local access = require("access")
local catalog_repo = require("catalog_repo")
local consts = require("consts")
local database = require("database")
local defaults = require("defaults")
local failure = require("failure")
local links = require("links")
local persist_types = require("persist_types")
local plugin_reads = require("plugin_reads")
local schema = require("schema")
local type_entries = require("type_entries")
local plugins = require("plugins")
local term_repo = require("term_repo")
local types = require("types")

local M = {}

local invalid = access.invalid
local with_snapshot = access.with_snapshot

function M.get_schema(catalog_id: string, request: types.GetSchemaRequest?): (types.SchemaView?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local wanted = request and request.generation
    local captured: { [string]: types.PluginIntent } = {}
    local compiled: types.Compiled? = nil
    local view: types.SchemaView?, verr: error? = with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.Catalog,
        _dialect: string): (types.SchemaView?, error?)
        local g, err = catalog_repo.generation(tx, catalog_id, wanted or catalog.generation)
        if err then return nil, err end
        if not g then return nil, errors.new({ kind = errors.NOT_FOUND, message = "schema generation not found", details = { code = "schema_generation_not_found" } }) end
        local declaration = g.declaration
        local c = g.compiled
        local attributes: { [string]: types.AttributeView } = {}
        for code, a in pairs(c.attributes) do
            attributes[code] = { id = a.id, type = a.type, form = a.form, scope = a.scope, cardinality = a.cardinality, index = a.index,
                index_contexts = a.index_contexts, unique = a.unique, vocabulary = a.vocabulary, default = a.default,
                plugin = c.aspects[a.aspect].plugin, config = a.config, width = schema.width_of(a) }
        end
        local families: { [string]: types.SchemaFamily } = {}
        for code, family in pairs(c.families) do
            families[code] = { code = family.code, levels = family.levels, item_level = family.item_level,
                requirements = family.requirements }
        end
        local dimensions: { types.SchemaDimension } = {}
        for i, dimension in ipairs(c.dimensions) do
            dimensions[i] = { name = dimension.name, members = dimension.members, fallback = dimension.fallback }
        end
        captured = catalog.plugin_state
        compiled = c
        return { access = { read = caller.allows("read"), write = caller.allows("write"), admin = caller.allows("admin") },
            schema_generation = wanted or catalog.generation, declaration = declaration, attributes = attributes,
            families = families, channels = c.channels or {},
            dimensions = dimensions, vocabularies = c.vocabularies, sources = c.sources, scopes = c.scopes or {}, plugins = {} }, nil
    end)
    if verr or not view or not compiled then return nil, verr end
    local views, perr = plugin_reads.list(catalog_id, captured, compiled)
    if perr or not views then return nil, perr end
    view.plugins = views
    return view, nil
end

-- policy_defaults requires independent catalog READ and ADMIN before Settings.
function M.policy_defaults(catalog_id: string): (types.Policy?, error?)
    local caller, err = access.reader(catalog_id)
    if err or not caller then return nil, err end
    if not caller.allows("admin") then
        return nil, errors.new({ kind = errors.PERMISSION_DENIED, message = "catalog administration is required",
            details = { code = "catalog_access_denied" } })
    end
    local exists, cerr = database.with_db(function(db: persist_types.Executor): (boolean?, error?)
        return catalog_repo.exists(db, catalog_id)
    end)
    if cerr then return nil, cerr end
    if not exists then return nil, failure.catalog_not_initialized() end
    return defaults.deployment()
end
-- schema_options lists the extensions available to a catalog reader.
function M.schema_options(catalog_id: string, _request: types.SchemaOptionsRequest?): (types.SchemaOptions?, error?)
    local _, access_err = access.reader(catalog_id)
    if access_err then return nil, access_err end
    local types_list, terr = type_entries.find()
    if terr or not types_list then return nil, terr end
    local db, derr = database.open()
    if derr or not db then return nil, derr end
    local catalog, cerr = catalog_repo.get(db, catalog_id)
    cerr = database.release(db, cerr)
    if cerr then return nil, cerr end
    if not catalog then return nil, failure.catalog_not_initialized() end
    local seams, discovery_err = plugins.seams()
    if discovery_err or not seams then return nil, discovery_err end
    local checks: { types.CheckOption } = {}
    local scope_list: { types.ScopeOption } = {}
    for id, claim in pairs(seams.claims) do
        local attribute, check = claim.attribute, claim.check
        if attribute and not claim.conflicting then
            table.insert(types_list, { id = id, title = attribute.title, form = attribute.form,
                indexes = attribute.indexes or { "none" }, target = attribute.target, config_schema = attribute.config_schema })
        end
        if check and not claim.conflicting then checks[#checks + 1] = { id = id, title = check.title, plugin = claim.owner } end
        if claim.scope and not claim.conflicting then scope_list[#scope_list + 1] = claim.scope end
    end
    table.sort(types_list, function(a: types.TypeOption, b: types.TypeOption): boolean return a.id < b.id end)
    table.sort(checks, function(a: types.CheckOption, b: types.CheckOption): boolean return a.id < b.id end)
    table.sort(scope_list, function(a: types.ScopeOption, b: types.ScopeOption): boolean return a.id < b.id end)
    local plugin_list, perr = plugin_reads.list(catalog_id, catalog.plugin_state, catalog.compiled, seams.plugins)
    if perr or not plugin_list then return nil, perr end
    local kinds, kerr = links.kinds()
    if kerr or not kinds then return nil, kerr end
    local link_kinds: { types.LinkKindOption } = {}
    for _, t in pairs(kinds) do link_kinds[#link_kinds + 1] = { kind = t.kind, binding = t.binding, title = t.title } end
    table.sort(link_kinds, function(a: types.LinkKindOption, b: types.LinkKindOption): boolean return a.kind < b.kind end)
    return { types = types_list, checks = checks, scopes = scope_list, plugins = plugin_list, link_kinds = link_kinds }, nil
end

-- list_terms(catalog_id, { vocabulary, parent?, retired?, limit?, after? }) pages a
-- vocabulary's terms by code; next is the cursor of the following page.
function M.list_terms(catalog_id: string, request: types.ListTermsRequest): (types.ListTermsResult?, error?)
    local caller, access_err = access.reader(catalog_id)
    if access_err or not caller then return nil, access_err end
    local limit = request.limit or consts.LIMITS.page
    if limit < 1 or limit > consts.LIMITS.page then return nil, invalid("limit must be 1.." .. consts.LIMITS.page) end
    return with_snapshot(caller, function(tx: persist_types.Executor, catalog: types.Catalog, _dialect: string): (types.ListTermsResult?, error?)
        if not catalog.compiled.vocabularies[request.vocabulary] then return nil, invalid("unknown vocabulary " .. tostring(request.vocabulary)) end
        local rows, err = term_repo.page(tx, catalog_id, request.vocabulary, { parent = request.parent, retired = request.retired, after = request.after }, limit + 1)
        if err or not rows then return nil, err end
        local terms: { types.TermView } = {}
        for i = 1, math.min(#rows, limit) do
            local t = rows[i]
            terms[i] = { code = t.code, labels = t.labels, parent = t.parent, retired = t.retired == 1 }
        end
        local next_cursor: string? = nil
        if #rows > limit then next_cursor = terms[limit].code end
        return { terms = terms, next = next_cursor }, nil
    end)
end

return M
