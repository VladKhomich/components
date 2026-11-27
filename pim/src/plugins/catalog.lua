-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local registry = require("registry")
local store = require("store")
local json = require("json")
local logger = require("logger"):named("kickside.pim.plugins.catalog")
local failure = require("failure")
local plugin_schema = require("plugin_schema")
local plugin_shape = require("plugin_shape")
local types = require("types")

local M = {}

local PLUGIN = "kickside.pim:plugin"
local CACHE = "kickside.pim.plugins:descriptions"

local function unknown_plugin(id: string): error
    return failure.invalid("unknown plugin " .. id, { code = "unknown_plugin", entry = id })
end

function M.open(id: string): (types.PluginBinding?, error?)
    if id:find("?", 1, true) then return nil, unknown_plugin(id) end
    local definition, err = contract.get(PLUGIN)
    if err then return nil, failure.coded(err, "contract_unavailable") end
    local binding, oerr = definition:open(id)
    if oerr then
        if oerr:kind() == errors.PERMISSION_DENIED then
            local ids, ierr = contract.find_implementations(PLUGIN)
            if ierr or not ids then return nil, ierr end
            for _, installed in ipairs(ids) do
                if installed == id then
                    return nil, failure.invalid("plugin is not admitted", { code = "plugin_not_admitted", plugin = id })
                end
            end
            return nil, unknown_plugin(id)
        end
        if oerr:kind() == errors.NOT_FOUND then return nil, unknown_plugin(id) end
        return nil, failure.coded(oerr, "contract_unavailable")
    end
    if not binding or not contract.is(binding, PLUGIN) then return nil, unknown_plugin(id) end
    return binding :: types.PluginBinding, nil
end

local function validate_tools(plugin: types.Described): error?
    if #plugin.tools == 0 then return nil end
    local definition, err = contract.get("kickside.agents:tools")
    if err or not definition then return err end
    local service, oerr = definition:open()
    if oerr or not service then return oerr end
    for _, tool in ipairs(plugin.tools) do
        local descriptor, ferr = service:find({ id = tool.id })
        if ferr and ferr:kind() ~= errors.INVALID and ferr:kind() ~= errors.NOT_FOUND then return ferr :: error end
        if type(descriptor) ~= "table" or descriptor.id ~= tool.id or type(descriptor.input_schema) ~= "table" then
            return failure.invalid("plugin tool descriptor is incomplete",
                { code = "plugin_tool_invalid", plugin = plugin.id, tool = tool.id })
        end
    end
    return nil
end

function M.load(id: string): (types.Described?, error?)
    local version, version_err = registry.current_version()
    if version_err then return nil, failure.coded(version_err, "plugin_revision_unavailable") end
    local binding, err = M.open(id)
    if err or not binding then return nil, err end
    local cache, cache_err = store.get(CACHE)
    if cache_err then return nil, failure.coded(cache_err, "plugin_cache_unavailable") end
    local revision = version:id()
    local known, lookup_err = cache:get(id)
    cache:release()
    if lookup_err and lookup_err:kind() ~= errors.NOT_FOUND then return nil, failure.coded(lookup_err, "plugin_cache_unavailable") end
    local entry = known :: { revision: integer, description: string }?
    if entry and entry.revision == revision then
        local decoded, decode_err = json.decode(entry.description)
        if decode_err then return nil, failure.coded(decode_err, "plugin_cache_invalid") end
        return decoded :: types.Described, nil
    end
    local raw, derr = binding:describe(table.create(0, 1))
    if derr then return nil, failure.coded(derr, "plugin_describe_invalid") end
    local described, serr = plugin_shape.describe(id, raw)
    if serr or not described then return nil, serr end
    local source, perr = plugin_schema.parse(id, (raw :: types.JsonObject).schema)
    if perr then return nil, perr end
    described.schema = source
    local terr = validate_tools(described)
    if terr then return nil, terr end
    local cache, cache_err = store.get(CACHE)
    if cache_err then return nil, failure.coded(cache_err, "plugin_cache_unavailable") end
    -- JSON retains the empty arrays in a description across store reads.
    local encoded, encode_err = json.encode(described)
    local save_err = encode_err
    if encoded then
        local _, err = cache:set(id, { revision = revision, description = encoded }, 3600)
        save_err = err
    end
    cache:release()
    if save_err then
        logger:warn("plugin description cache write failed", { plugin = id, error = tostring(save_err) })
    end
    return described, nil
end

function M.list(): ({ types.PluginDiscovery }?, error?)
    local ids, err = contract.find_implementations(PLUGIN)
    if err or not ids then return nil, err end
    table.sort(ids)
    local out: { types.PluginDiscovery } = {}
    for _, id in ipairs(ids) do
        local described, problem = M.load(id)
        if problem and problem:kind() ~= errors.INVALID then return nil, problem end
        out[#out + 1] = { id = id, described = described, problem = problem }
    end
    return out, nil
end

type Claim = { owner: string, conflicting: string?, attribute: types.PluginType?, check: types.PluginCheck?,
    scope: types.ScopeOption?, link: types.LinkKindOption?, app: types.UIApp?, pack: types.Pack? }
type Seams = { plugins: { types.PluginDiscovery }, claims: { [string]: Claim } }
M.Seams = Seams

function M.seams(): (Seams?, error?)
    local installed, err = M.list()
    if err or not installed then return nil, err end
    local claims: { [string]: Claim } = {}
    local function claim(id: string, owner: string): Claim
        local held = claims[id]
        if not held then
            held = { owner = owner }
            claims[id] = held
        elseif held.owner ~= owner then held.conflicting = held.conflicting or owner end
        return held
    end
    for _, entry in ipairs(installed) do
        local p = entry.described
        if p then
            for _, attribute in ipairs(p.types) do claim(attribute.id, p.id).attribute = attribute end
            for _, check in ipairs(p.checks) do claim(check.id, p.id).check = check end
            for _, scope in ipairs(p.scopes) do claim(scope.id, p.id).scope = scope end
            for _, link in ipairs(p.link_kinds) do claim(link.kind, p.id).link = link end
            for _, app in ipairs(p.ui_apps) do claim(app.id, p.id).app = app end
            for _, pack in ipairs(p.packs) do claim(pack.id, p.id).pack = pack end
        end
    end
    return { plugins = installed, claims = claims }, nil
end

function M.seam(seams: Seams, id: string): (Claim?, error?)
    local claim = seams.claims[id]
    if claim and claim.conflicting then
        return nil, failure.invalid("schema names a seam claimed by multiple plugins",
            { code = "plugin_seam_conflict", seam = id, plugin = claim.owner, conflicting_plugin = claim.conflicting })
    end
    return claim, nil
end

function M.admit(compiled: types.Compiled, previous: types.Compiled?, discovered: Seams?): error?
    local active = compiled.plugins
    local was = previous and previous.plugins or {}
    compiled.seam_owners = {}
    if not discovered and not next(active) and not next(was) and not next(compiled.scopes) then
        local custom = false
        for _, attr in pairs(compiled.attributes) do
            if not attr.type:find("^kickside%.pim%.types:") or attr.config.target or attr.config.members then custom = true; break end
        end
        if not custom then return nil end
    end
    local seams, err = discovered, nil
    if not seams then seams, err = M.seams() end
    if err or not seams then return err end
    for _, entry in ipairs(seams.plugins) do
        local p = entry.described
        if p and active[p.id] then
            for _, required in ipairs(p.requires) do
                if not active[required] then
                    return failure.invalid("required plugin is inactive", { code = "plugin_required", plugin = p.id, required = required })
                end
            end
        end
    end
    for id, claim in pairs(seams.claims) do
        if active[claim.owner] and not claim.conflicting then compiled.seam_owners[id] = claim.owner end
    end
    local function seam(id: string): error?
        local claim, conflict = M.seam(seams :: Seams, id)
        if conflict then return conflict end
        local owner = (claim and claim.owner) or (previous and previous.seam_owners and previous.seam_owners[id])
        if owner and not active[owner] then
            return failure.invalid("schema names an inactive plugin's seam", { code = was[owner] and "plugin_seam_in_use" or "plugin_seam_unowned", plugin = owner, seam = id })
        end
        return nil
    end
    local function target(config: types.AttributeConfig): error?
        if config.target then
            local err = seam(config.target)
            if err then return err end
        end
        for _, member in pairs(config.members or {}) do
            local err = target(member)
            if err then return err end
        end
        return nil
    end
    for _, attribute in pairs(compiled.attributes) do
        local err = seam(attribute.type) or target(attribute.config)
        if err then return err end
    end
    for scope in pairs(compiled.scopes) do
        local err = seam(scope)
        if err then return err end
    end
    for _, family in pairs(compiled.families) do
        for _, check in ipairs(family.checks) do
            local err = seam(check.binding)
            if err then return err end
        end
    end
    return nil
end

return M
