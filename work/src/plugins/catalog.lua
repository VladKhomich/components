-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local call = require("call")
local plugin_rules = require("plugin_rules")
local plugin_schema = require("plugin_schema")
local values = require("values")
local schema = require("schema")
local consts = require("consts")
local contract = require("contract")
local types = require("types")
local hash = require("hash")
local M = {}

local invalid = failure.invalid_code

function M.load(id: string, listed: boolean?): (types.Plugin?, error?, types.JsonObject?)
    local client, oerr = call.open(id, listed)
    if oerr or not client then return nil, oerr end
    local raw, err = client:describe(table.create(0, 1))
    if err then return nil, err end
    local plugin, perr, schema = plugin_rules.describe(id, raw)
    if perr or not plugin then return nil, perr, schema end
    local source, serr = plugin_schema.parse(id, (raw :: types.PluginDescription).capabilities
        and (raw :: types.PluginDescription).capabilities.schema)
    if serr then return nil, serr end
    local digest, herr = hash.sha256(values.canonical(raw))
    if herr or not digest then return nil, herr end
    plugin.described_digest = tostring(digest)
    plugin.schema = source
    return plugin, nil
end

function M.namespaces(bindings: { string }): { [string]: boolean }
    local found: { [string]: boolean } = {}
    for _, binding in ipairs(bindings) do
        local namespace = binding:match("^([^:]+):")
        if namespace then found[namespace] = true end
    end
    return found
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

function M.compile(entries: { types.PluginDecl }?, load_defaults: (string) -> (types.JsonObject?, error?), configs: { [string]: types.JsonObject }?, board_id: string?, previous: { types.PluginDecl }?): ({ types.PluginDecl }?, error?, { [string]: types.Plugin }?)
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
    return out, nil, seen
end

function M.owns(active: { types.Plugin }, id: string, capability: "scopes" | "search_resolvers" | "operands"): (boolean, types.PluginSelection?)
    for _, plugin in ipairs(active) do
        if capability == "operands" then
            for _, binding in ipairs(plugin.operands) do if binding == id then return true, nil end end
        else
            local choices = capability == "scopes" and plugin.scopes or plugin.search_resolvers
            for _, choice in ipairs(choices) do if choice.id == id then return true, choice end end
        end
    end
    return false, nil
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

function M.field_types(admitted: { [string]: types.Plugin }): ({ types.FieldTypeOption }?, error?)
    local field_types, err = schema.plugin_types(admitted)
    if err or not field_types then return nil, err end
    local out: { types.FieldTypeOption } = {}
    for id, form in pairs(consts.KINDS) do
        out[#out + 1] = { id = id, title = id:gsub("_", " "):gsub("^%l", string.upper), form = form }
    end
    for _, descriptor in pairs(field_types) do out[#out + 1] = descriptor end
    table.sort(out, function(a: types.FieldTypeOption, b: types.FieldTypeOption): boolean
        if a.title == b.title then return a.id < b.id end
        return a.title < b.title
    end)
    return out, nil
end

function M.inactive_type(id: string, in_use: boolean): error
    if in_use then return invalid("plugin_seam_in_use", "field type " .. id .. " requires its plugin") end
    local namespace = id:match("^([^:]+):")
    local bindings, err = contract.find_implementations("kickside.work:plugin")
    if err then return err end
    for _, binding in ipairs(bindings or {}) do
        if binding:match("^([^:]+):") == namespace then
            local plugin, load_err = M.load(binding, true)
            if load_err then
                local kind, code = load_err:kind(), (load_err:details() or {}).code
                if kind ~= errors.NOT_FOUND and kind ~= errors.PERMISSION_DENIED and code ~= "unknown_plugin"
                    and code ~= "plugin_not_admitted" then return load_err end
            end
            for _, descriptor in ipairs(plugin and plugin.field_types or {}) do
                if descriptor.id == id then return invalid("plugin_seam_unowned", "field type " .. id .. " requires its plugin") end
            end
        end
    end
    return invalid("unknown_type", "unknown type " .. id)
end

return M
