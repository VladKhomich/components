-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry_values = require("registry_values")
local funcs = require("funcs")
-- Plugin declarations define admission, effective configuration and declared seams.
local plugin_schema = require("plugin_schema")
local registry = require("registry")
local worker = require("worker")
local shape = require("shape")
local types = require("types")
local values = require("values")

local M = {}

M.TYPE = "kickside.work.plugin"
M.PROVIDER = "kickside.work:schema_provider"
M.INTERFACE_VERSION = 1

local EMPTY_SCHEMA: types.JsonObject = { type = "object", additionalProperties = false }

local function invalid(message: string): error
    return errors.new({ details = { code = "plugin_invalid" }, kind = errors.INVALID, message = message })
end

-- Schema inspection follows local references and every JSON Schema container.
local function secret(schema: unknown, path: string): (string?, error?)
    local seen: { [table]: boolean } = {}
    local remaining = 4096
    local function visit(raw: unknown, at: string, depth: integer): (string?, error?)
        if type(raw) ~= "table" then return nil, nil end
        if seen[raw :: table] then return nil, nil end
        remaining = remaining - 1
        if depth > 32 or remaining < 0 then return nil, invalid("plugin schema exceeds its inspection bound") end
        seen[raw :: table] = true
        local node = raw :: { [string]: unknown }
        if node.format == "password" or node.writeOnly == true then return at, nil end
        if node["$ref"] ~= nil then
            local ref = node["$ref"]
            if type(ref) ~= "string" or ref:sub(1, 2) ~= "#/" then return nil, invalid("plugin schema references must resolve locally") end
            local resolved: unknown = schema
            for part in (ref :: string):sub(3):gmatch("[^/]+") do
                local key = part:gsub("~1", "/"):gsub("~0", "~")
                if type(resolved) ~= "table" then return nil, invalid("plugin schema reference is unresolved") end
                resolved = (resolved :: { [string]: unknown })[key]
            end
            if resolved == nil then return nil, invalid("plugin schema reference is unresolved") end
            local found, err = visit(resolved, at, depth + 1)
            if found or err then return found, err end
        end
        local properties = node.properties
        if type(properties) == "table" then
            for key, value in pairs(properties :: { [string]: unknown }) do
                local found, err = visit(value, at .. "." .. key, depth + 1)
                if found or err then return found, err end
            end
        end
        for _, key in ipairs({ "items", "additionalProperties", "anyOf", "oneOf", "allOf", "$defs", "definitions", "patternProperties", "prefixItems", "contains", "not", "if", "then", "else", "dependentSchemas", "unevaluatedProperties", "unevaluatedItems" }) do
            local child = node[key]
            if type(child) == "table" then
                if key == "anyOf" or key == "oneOf" or key == "allOf" or key == "prefixItems" or key == "$defs" or key == "definitions" or key == "patternProperties" or key == "dependentSchemas" then
                    for _, value in pairs(child :: { [unknown]: unknown }) do
                        local found, err = visit(value, at .. "." .. key, depth + 1)
                        if found or err then return found, err end
                    end
                else
                    local found, err = visit(child, at .. "[]", depth + 1)
                    if found or err then return found, err end
                end
            end
        end
        return nil, nil
    end
    return visit(schema, path, 1)
end

local function invalid_projection(code: string, plugin: string, message: string): error
    return errors.new({ kind = errors.INVALID, message = message, details = { code = code, plugin = plugin } })
end

local function projections(plugin: string, raw: unknown): ({ types.PluginProjection }?, error?)
    if raw == nil then return {}, nil end
    if type(raw) ~= "table" then return nil, invalid_projection("plugin_projection_invalid", plugin, "projections must be a list") end
    local out: { types.PluginProjection } = {}
    local kinds: { [string]: boolean } = {}
    for key, value in pairs(raw :: { [unknown]: unknown }) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > #(raw :: { unknown }) or type(value) ~= "table" then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "projections must be a list of declarations")
        end
    end
    for _, value in ipairs(raw :: { unknown }) do
        local p = value :: { [string]: unknown }
        if type(p.kind) ~= "string" or p.kind == "" or kinds[p.kind :: string] then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "projection kinds must be nonempty and distinct")
        end
        if p.input ~= "state" and p.input ~= "events" then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin projection input is state or events")
        end
        local revision = p.revision
        if revision == nil then revision = 1 end
        if type(revision) ~= "number" or revision % 1 ~= 0 or revision < 1 then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "projection revision is a positive integer")
        end
        if p.input == "state" and p.events ~= nil then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "state projections take no event filter")
        end
        local start_seq: integer? = nil
        if p.start_seq ~= nil then
            start_seq = type(p.start_seq) == "number" and math.tointeger(p.start_seq) or nil
            if p.input ~= "events" or not start_seq or start_seq < 1 then
                return nil, invalid_projection("plugin_projection_invalid", plugin, "start_seq is a positive integer for event projections")
            end
        end
        local ref = p.worker_ref
        local id = type(ref) == "string" and (ref :: string):match("^func://(.+)$") or nil
        if not id then return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin workers require a func:// reference") end
        local entry, err = registry.get(id)
        if err and err:kind() ~= errors.NOT_FOUND then return nil, errors.wrap(err, "plugin worker lookup") end
        if not entry then return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin projection worker is missing") end
        if not entry.meta or entry.meta.type ~= "projection.worker" then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin worker must declare projection.worker")
        end
        local binding, perr = worker.parse(ref :: string, true)
        if perr or not binding then return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin worker reference is invalid") end
        local _, verr = worker.validate(binding, false)
        if verr then
            if verr:kind() ~= errors.INVALID then return nil, verr end
            return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin projection worker declaration is invalid")
        end
        if p.input == "events" and type(p.events) ~= "table" then return nil, invalid_projection("plugin_projection_invalid", plugin, "projection events must be a list") end
        local events: { string } = {}
        for key, event in pairs((p.events or {}) :: { [unknown]: unknown }) do
            if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > #(p.events :: { unknown }) or type(event) ~= "string" or event == "" then
                return nil, invalid_projection("plugin_projection_invalid", plugin, "projection events must be a list of event types")
            end
        end
        for _, event in ipairs((p.events or {}) :: { string }) do events[#events + 1] = event end
        kinds[p.kind :: string] = true
        out[#out + 1] = { kind = p.kind :: string, worker_ref = ref :: string, input = p.input :: string,
            revision = math.tointeger(revision) :: integer, events = events, start_seq = start_seq }
    end
    return out, nil
end

local function tools(plugin: string, raw: unknown): ({ string }?, error?)
    local function invalid_tool(): error
        return errors.new({ kind = errors.INVALID, message = "plugin tools must name registered tools", details = { code = "plugin_tool_invalid", plugin = plugin } })
    end
    if raw == nil then return {}, nil end
    if type(raw) ~= "table" then return nil, invalid_tool() end
    local out: { string } = {}
    for key, id in pairs(raw :: { [unknown]: unknown }) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > #(raw :: { unknown }) or type(id) ~= "string" or id == "" then
            return nil, invalid_tool()
        end
    end
    for _, id in ipairs(raw :: { string }) do
        local _, err = funcs.call("kickside.work.domain:validate_tool", { plugin = plugin, tool = id })
        if err then return nil, err end
        out[#out + 1] = id
    end
    return out, nil
end

-- load reads the manifest id.
function M.load(id: string): (types.Plugin?, error?)
    local entry, err = registry.get(id)
    if err and err:kind() ~= errors.NOT_FOUND then return nil, err end
    local meta: unknown
    local manifest: string?
    local actor: string?
    if entry and entry.kind == "contract.binding" then
        local described, describe_err = funcs.call("kickside.work.plugins:catalog", { id = id })
        if describe_err then return nil, describe_err end
        meta = described
        if type(meta) ~= "table" then return nil, invalid(id .. " must describe an object") end
        local info = meta :: { [string]: unknown }
        local namespace = id:match("^([^:]+):")
        if type(info.manifest) ~= "string" or info.manifest == id or info.manifest:match("^([^:]+):") ~= namespace then
            return nil, invalid(id .. " custody manifest must be in its own namespace")
        end
        manifest = info.manifest
        if info.attachment_actor ~= nil then
            if type(info.attachment_actor) ~= "string" or not namespace
                or info.attachment_actor:sub(1, #namespace + 8) ~= "system:" .. namespace .. "." then
                return nil, invalid(id .. " attachment actor must be owned by the plugin")
            end
            actor = info.attachment_actor
        end
    elseif entry and entry.kind == "registry.entry" and entry.meta.type == M.TYPE and entry.meta.binding == nil then
        meta = registry_values.canonical(entry.meta)
    else
        return nil, errors.new({ kind = errors.INVALID, message = "unknown plugin " .. id, details = { code = "unknown_plugin", plugin = id } })
    end
    if type(meta) ~= "table" then return nil, invalid(id .. " is not a plugin") end
    local m = meta :: { [string]: unknown }
    if m.interface_version ~= M.INTERFACE_VERSION then
        return nil, errors.new({ kind = errors.INVALID, message = id .. " requires an unsupported plugin interface version",
            details = { code = "plugin_interface_version_unsupported", plugin = id } })
    end
    local schema: types.JsonObject = EMPTY_SCHEMA
    if m.config_schema ~= nil then
        if type(m.config_schema) ~= "table" or (m.config_schema :: { [string]: unknown }).type ~= "object" then
            return nil, invalid(id .. " config_schema must describe an object")
        end
        schema = m.config_schema :: types.JsonObject
        local leak, inspection_err = secret(schema, "config")
        if inspection_err then return nil, inspection_err end
        if leak then return nil, invalid(id .. " declares secret " .. leak .. "; secrets belong in its attachment or a connection") end
    end
    for _, field in ipairs({ "title", "description", "icon", "category", "settings", "attachment" }) do
        if m[field] ~= nil and type(m[field]) ~= "string" then return nil, invalid(id .. " " .. field .. " must be a string") end
    end
    if type(m.attachment) ~= "string" or m.attachment == "" then return nil, invalid(id .. " attachment is required") end
    local attachment, aerr = registry.get(m.attachment :: string)
    if aerr and aerr:kind() ~= errors.NOT_FOUND then return nil, aerr end
    if not attachment or attachment.kind ~= "contract.binding" then return nil, invalid(id .. " attachment must name a component binding") end
    local lists: { [string]: { string } } = { requires = {}, seams = {} }
    for key, list in pairs(lists) do
        if m[key] ~= nil and type(m[key]) ~= "table" then return nil, invalid(id .. " " .. key .. " is a list of ids") end
        for index in pairs((m[key] or {}) :: { [unknown]: unknown }) do
            if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #(m[key] :: { unknown }) then
                return nil, invalid(id .. " " .. key .. " is a list of ids")
            end
        end
        for _, value in ipairs((m[key] or {}) :: { unknown }) do
            if type(value) ~= "string" or value == "" then return nil, invalid(id .. " " .. key .. " is a list of ids") end
            list[#list + 1] = value
        end
    end
    local declared_tools, terr = tools(id, m.tools)
    if terr then return nil, terr end
    local source, serr = plugin_schema.parse(id, m.schema)
    if serr then return nil, serr end
    local declared, perr = projections(id, m.projections)
    if perr then return nil, perr end
    return { manifest = manifest, attachment_actor = actor, interface_version = M.INTERFACE_VERSION, tools = declared_tools :: { string }, projections = declared :: { types.PluginProjection }, id = id, title = m.title :: string?, description = m.description :: string?, icon = m.icon :: string?, category = m.category :: string?, settings = m.settings :: string?,
        attachment = m.attachment :: string?, config_schema = schema, schema = source, requires = lists.requires :: { string }, seams = lists.seams :: { string } }, nil
end

function M.implementations(): ({ string }?, error?)
    local ids, err = funcs.call("kickside.work.plugins:catalog", table.create(0, 1))
    return ids :: { string }?, err
end

-- Resolve the schema for this board in the caller's context.
function M.resolve_schema(p: types.Plugin, ctx: types.ResolveContext): (types.PluginSchema?, error?)
    return plugin_schema.resolve(p.id, p.schema, M.PROVIDER,
        { board_id = ctx.board_id, plugin = p.id, config = ctx.config, current = ctx.current }, values.canonical)
end

-- Effective configuration overlays board values on deployment values.
function M.effective(p: types.Plugin, app: types.JsonObject, own: types.JsonObject?): (types.JsonObject?, error?)
    local config: types.JsonObject = table.create(0, 1)
    for k, v in pairs(app) do config[k] = v end
    for k, v in pairs(own or {}) do config[k] = v end
    local err = shape.check(shape.tolerant(p.config_schema), config, p.id .. " effective config")
    if err then return nil, errors.new({ kind = errors.INVALID, message = err:message(), details = { code = "plugin_config_invalid", plugin = p.id } }) end
    return config, nil
end

return M
