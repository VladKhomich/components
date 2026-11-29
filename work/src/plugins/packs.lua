-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local contract = require("contract")
local hash = require("hash")
local local_types = require("local_types")
local pack_catalog = require("pack_catalog")
local plugin_rules = require("plugin_rules")
local registry = require("registry")
local registry_values = require("registry_values")
local security = require("security")
local types = require("types")
local values = require("values")
local M = {}

local function sources(id: string?): ({ [string]: local_types.PackSource }?, error?)
    local bindings, err = contract.find_implementations("kickside.work:plugin")
    if err then return nil, err end
    local namespace = id and id:match("^([^:]+):")
    local plugin_namespaces: { [string]: boolean } = {}
    local packs: { [string]: local_types.PackSource } = {}
    for _, binding in ipairs(bindings or {}) do
        local owner = binding:match("^([^:]+):")
        if owner then plugin_namespaces[owner] = true end
        if not id or owner == namespace then
            local visible, access_err = security.can("registry.get", binding)
            if access_err then return nil, access_err end
            if visible then
                local plugin, describe_err = catalog.load(binding, true)
                if describe_err and describe_err:kind() ~= errors.INVALID and (describe_err:details() or {}).code ~= "plugin_not_admitted" then
                    return nil, describe_err
                end
                for _, pack in ipairs(plugin and plugin.packs or {}) do
                    if not id or pack.id == id then
                        if packs[pack.id] then
                            packs[pack.id].problem = "pack id is declared by multiple plugins"
                        else
                            packs[pack.id] = { meta = pack :: types.JsonObject, data = pack.data }
                        end
                    end
                end
            end
        end
    end
    if id then
        if namespace and plugin_namespaces[namespace] then return packs, nil end
        local entry, lookup_err = registry.get(id)
        if lookup_err then return nil, lookup_err end
        if entry then
            local is_pack = entry.kind == "registry.entry" and (entry.meta or {}).type == "kickside.work.pack"
            packs[id] = { meta = entry.meta, data = entry.data, problem = not is_pack and "entry must declare kickside.work.pack" or nil }
        end
    else
        local entries, find_err = registry.find({ [".kind"] = "registry.entry", ["meta.type"] = "kickside.work.pack" })
        if find_err then return nil, find_err end
        for _, entry in ipairs(entries or {}) do
            local owner = entry.id:match("^([^:]+):")
            if owner and not plugin_namespaces[owner] then packs[entry.id] = { meta = entry.meta, data = entry.data } end
        end
    end
    return packs, nil
end

local function digest(data: unknown): (string?, error?)
    local result, err = hash.sha256(values.canonical(data))
    if err then return nil, err end
    return tostring(result), nil
end

local function decode(id: string, source: local_types.PackSource): (types.Pack?, error?)
    local meta = source.meta or {}
    local problem = source.problem
    for _, key in ipairs({ "title", "version", "icon", "description" }) do
        if type(meta[key]) ~= "string" or meta[key] == "" then problem = problem or "pack metadata requires " .. key end
    end
    if problem then return nil, errors.new({ kind = errors.INVALID, message = problem, details = { code = "invalid_pack" } }) end
    local data, err = pack_catalog.validate(source.data)
    if err or not data then return nil, err end
    local plugins: { types.PluginView } = {}
    for _, required in ipairs(data.requires) do
        local manifest, ierr = catalog.load(required)
        if ierr and ierr:kind() ~= errors.INVALID then return nil, ierr end
        plugins[#plugins + 1] = { plugin = required, installed = manifest ~= nil or (ierr and ierr:details().code ~= "unknown_plugin") == true,
            title = manifest and manifest.title, description = manifest and manifest.description, icon = manifest and manifest.icon,
            config_schema = manifest and manifest.config_schema,
            active = false, requires = manifest and manifest.requires or {}, tools = manifest and plugin_rules.tool_ids(manifest.tools) or {},
            lifecycle = ierr and { state = "failed", error = { kind = ierr:kind(), code = ierr:details().code, message = ierr:message() } } or { state = "ready" },
            projections = table.create(0, 1), problem = ierr and { code = ierr:details().code, message = ierr:message() } or nil }
    end
    local hash, herr = digest(data)
    if herr or not hash then return nil, herr end
    return { id = id, title = meta.title :: string, version = meta.version :: string, icon = meta.icon :: string,
        description = meta.description :: string, digest = hash, requires = data.requires, plugins = plugins, data = data }, nil
end

function M.load(id: string, version: string?): (types.Pack?, error?)
    local all, err = sources(id)
    if err or not all then return nil, err end
    local source = all[id]
    if not source then return nil, errors.new({ kind = errors.NOT_FOUND, message = "pack is unavailable", details = { code = "pack_unavailable", pack = id } }) end
    local pack, perr = decode(id, source)
    if perr or not pack then return nil, perr end
    if version ~= nil and version ~= pack.version then
        return nil, errors.new({ kind = errors.NOT_FOUND, message = "requested pack version is unavailable", details = { code = "pack_version_unavailable", pack = id, version = version } })
    end
    return pack, nil
end

function M.list(): (types.PackDiscovery?, error?)
    local all, err = sources()
    if err or not all then return nil, err end
    local packs: { types.PackSummary } = {}
    for id, source in pairs(all) do
        local pack, perr = decode(id, source)
        if perr then
            if perr:kind() ~= errors.INVALID then return nil, perr end
            local meta = source.meta or {}
            packs[#packs + 1] = { id = id, title = type(meta.title) == "string" and meta.title or nil,
                version = type(meta.version) == "string" and meta.version or nil,
                icon = type(meta.icon) == "string" and meta.icon or nil, description = type(meta.description) == "string" and meta.description or nil,
                problem = { code = "invalid_pack", message = perr:message() } }
        elseif pack then
            packs[#packs + 1] = { id = id, title = pack.title, version = pack.version, icon = pack.icon,
                description = pack.description, digest = pack.digest, requires = pack.requires, plugins = pack.plugins }
        end
    end
    table.sort(packs, function(a: types.PackSummary, b: types.PackSummary): boolean return a.id < b.id end)
    return { packs = packs }, nil
end

function M.revision(id: string): (types.PackRevision?, error?)
    local all, err = sources(id)
    if err then
        if err:kind() == errors.NOT_FOUND or err:kind() == errors.PERMISSION_DENIED then return nil, nil end
        return nil, err
    end
    local pack = all and all[id]
    if not pack or pack.problem then return nil, nil end
    local value, derr = digest(registry_values.canonical(pack.data))
    if derr then return nil, derr end
    return { version = (pack.meta or {}).version :: string, digest = value }, nil
end

function M.is_outdated(current: types.PackRevision?, version: string, stored_digest: string): boolean
    return not current or current.version ~= version or current.digest ~= stored_digest
end

return M
