-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local call = require("call")
local plugin_rules = require("plugin_rules")
local plugin_schema = require("plugin_schema")
local values = require("values")
local registry_values = require("registry_values")
local registry = require("registry")
local shape = require("shape")
local types = require("types")
local hash = require("hash")
local M = {}

local FIELD_TYPE = "kickside.work.type"

local function invalid(code: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code } })
end

function M.load(id: string, listed: boolean?): (types.Plugin?, error?, types.JsonObject?)
    local client, oerr = call.open(id, listed)
    if oerr or not client then return nil, oerr end
    local raw, err = client:describe(table.create(0, 1))
    if err then return nil, err end
    local plugin, perr, schema = plugin_rules.describe(id, raw)
    if perr or not plugin then return nil, perr, schema end
    local attachment, aerr = registry.get(plugin.attachment)
    if aerr and aerr:kind() ~= errors.NOT_FOUND then return nil, aerr end
    if not attachment or attachment.kind ~= "contract.binding" then
        return nil, invalid("plugin_invalid", id .. " attachment must name a component binding")
    end
    local source, serr = plugin_schema.parse(id, (raw :: types.PluginDescription).capabilities
        and (raw :: types.PluginDescription).capabilities.schema)
    if serr then return nil, serr end
    local digest, herr = hash.sha256(values.canonical(raw))
    if herr or not digest then return nil, herr end
    plugin.described_digest = tostring(digest)
    plugin.schema = source
    return plugin, nil
end

function M.resolve_schema(plugin: types.Plugin, ctx: types.ResolveContext): (types.PluginSchema?, error?)
    return plugin_schema.resolve(plugin.id, plugin.schema, "kickside.work:schema_provider",
        { board_id = ctx.board_id, plugin = plugin.id, config = ctx.config, current = ctx.current }, values.canonical)
end

function M.validate_config(id: string, config: types.JsonObject): error?
    local client, err = call.open(id)
    if err or not client then return err end
    local accepted, verr = client:validate_config(config)
    if verr then return verr end
    if accepted ~= true then return invalid("plugin_config_invalid", id .. " refused its configuration") end
    return nil
end

function M.effective(plugin: types.Plugin, load_defaults: (string) -> (types.JsonObject?, error?), own: types.JsonObject?): (types.JsonObject?, error?)
    local app: types.JsonObject = {}
    if plugin.settings then
        local values, err = load_defaults(plugin.settings)
        if err or not values then return nil, err end
        app = values
    end
    return plugin_rules.effective(plugin, app, own)
end

function M.compile(entries: { types.PluginDecl }?, load_defaults: (string) -> (types.JsonObject?, error?), configs: { [string]: types.JsonObject }?, board_id: string?, previous: { types.PluginDecl }?): ({ types.PluginDecl }?, error?)
    if #(entries or {}) > 200 then return nil, invalid("plugin_limit", "a board activates at most 200 plugins") end
    local out: { types.PluginDecl } = {}
    local seen: { [string]: types.Plugin } = {}
    for _, entry in ipairs(entries or {}) do
        if seen[entry.use] then return nil, invalid("plugin_duplicate", "plugin activation is unique") end
        local plugin, err = M.load(entry.use)
        if err or not plugin then return nil, err end
        seen[entry.use] = plugin
        local config = (configs or {})[entry.use] or {}
        local effective, eerr = M.effective(plugin, load_defaults, config)
        if eerr then return nil, eerr end
        local resolved = entry.schema
        if board_id then
            local current = nil
            for _, old in ipairs(previous or {}) do if old.use == entry.use then current = old.schema end end
            local serr: error?
            resolved, serr = M.resolve_schema(plugin, { board_id = board_id, config = effective or {}, current = current })
            if serr then return nil, serr end
        end
        out[#out + 1] = { use = entry.use, attachment_kind = plugin.attachment, schema = resolved }
    end
    for _, activation in ipairs(out) do
        for _, required in ipairs(seen[activation.use].requires) do
            if not seen[required] then return nil, invalid("plugin_required", activation.use .. " requires " .. required) end
        end
    end
    return out, nil
end
function M.seam(id: string, entries: { types.PluginDecl }?, in_use: boolean?, kind: string?): error?
    local entry, err = registry.get(id)
    if err and err:kind() ~= errors.NOT_FOUND then return err end
    if kind and (not entry or (entry.meta or {}).type ~= "kickside.work." .. kind) then
        return invalid("unknown_" .. kind, "unknown " .. kind .. " " .. id)
    end
    if err or not entry then return invalid("plugin_seam_unowned", "seam is unavailable or its plugin is unlisted") end
    local owner = (entry.meta or {}).plugin
    for _, plugin in ipairs(entries or {}) do
        if plugin.use == owner then
            local manifest, merr = M.load(plugin.use)
            if merr or not manifest then return merr end
            for _, seam in ipairs(manifest.seams) do if seam == id then return nil end end
            return invalid("plugin_seam_unowned", "plugin does not declare seam " .. id)
        end
    end
    return invalid(in_use and "plugin_seam_in_use" or "plugin_seam_unowned", "seam " .. id .. " requires its listed plugin")
end
function M.selection(active: { types.PluginDecl }?, id: string, capability: "scopes" | "search_resolvers"): (types.PluginSelection?, error?)
    local namespace = id:match("^([^:]+):")
    for _, activation in ipairs(active or {}) do
        if namespace and activation.use:match("^([^:]+):") == namespace then
            local plugin, err = M.load(activation.use)
            if err then return nil, err end
            if plugin then
                local choices = capability == "scopes" and plugin.scopes or plugin.search_resolvers
                for _, choice in ipairs(choices) do if choice.id == id then return choice, nil end end
            end
        end
    end
    return nil, nil
end

-- A field type declares data only. Validation and discovery read the same descriptor.
local function descriptor(entry: registry.Entry): (types.FieldType?, error?)
    local id = entry.id
    local meta = registry_values.canonical(entry.meta)
    if type(meta) ~= "table" then return nil, errors.new({ details = { code = "unknown_type" }, kind = errors.INVALID, message = id .. " is not a work type" }) end
    local m = meta :: { [string]: unknown }
    if m.type ~= FIELD_TYPE or type(m.form) ~= "string" then return nil, errors.new({ details = { code = "unknown_type" }, kind = errors.INVALID, message = id .. " is not a work type" }) end
    if m.normalize ~= nil or m.validate ~= nil then
        return nil, invalid("plugin_type_callbacks_unsupported", "field types take no normalize or validate callbacks")
    end
    local indexes: { string }? = nil
    if type(m.indexes) == "table" then
        local list: { string } = {}
        for _, k in ipairs(m.indexes :: { unknown }) do
            if type(k) == "string" then list[#list + 1] = k end
        end
        indexes = list
    end
    local config_schema: types.JsonObject? = nil
    if m.config_schema ~= nil then
        if type(m.config_schema) ~= "table" or (m.config_schema :: { [string]: unknown }).type ~= "object" then
            return nil, errors.new({ details = { code = "unknown_type" }, kind = errors.INVALID, message = id .. " config_schema must describe an object" })
        end
        config_schema = m.config_schema :: types.JsonObject
    end
    return { form = m.form :: string, indexes = indexes, config_schema = config_schema }, nil
end

function M.load_type(id: string): (types.FieldType?, error?)
    local entry, err = registry.get(id)
    if err and err:kind() ~= errors.NOT_FOUND then return nil, err end
    if not entry then return nil, invalid("unknown_type", "unknown type " .. id) end
    return descriptor(entry)
end

function M.field_types(): ({ types.FieldTypeOption }?, error?)
    local entries, err = registry.find({ [".kind"] = "registry.entry", ["meta.type"] = FIELD_TYPE })
    if err then return nil, err end
    local out: { types.FieldTypeOption } = {}
    for _, entry in ipairs(entries or {}) do
        local kind = descriptor(entry)
        if kind then
            local meta = entry.meta or {}
            local title = type(meta.title) == "string" and meta.title :: string or "Custom field type"
            out[#out + 1] = { id = entry.id, title = title, form = kind.form, indexes = kind.indexes, config_schema = kind.config_schema }
        end
    end
    table.sort(out, function(a: types.FieldTypeOption, b: types.FieldTypeOption): boolean
        if a.title == b.title then return a.id < b.id end
        return a.title < b.title
    end)
    return out, nil
end

function M.field(declaration: types.FieldDecl, entries: { types.PluginDecl }?, in_use: boolean?): (string?, error?)
    local id = declaration.type :: string
    local err = M.seam(id, entries, in_use, "type")
    if err then return nil, err end
    local kind, kerr = M.load_type(id)
    if kerr or not kind then return nil, kerr end
    if declaration.form and declaration.form ~= kind.form then return nil, invalid("invalid_schema", "field form differs from its declared type") end
    if declaration.index and declaration.index ~= "none" and kind.indexes then
        local found = false
        for _, index in ipairs(kind.indexes) do if index == declaration.index then found = true end end
        if not found then return nil, invalid("invalid_schema", "field type refuses this index") end
    end
    if kind.config_schema then
        local cerr = shape.check(shape.tolerant(kind.config_schema :: types.JsonObject), declaration.config or {}, "field config")
        if cerr then return nil, cerr end
    end
    return kind.form, nil
end

return M
