-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local failure = require("failure")
local hash = require("hash")
local shape = require("shape")
local types = require("types")
local values = require("values")

local M = {}

local EMPTY_SCHEMA: types.JsonObject = { type = "object", additionalProperties = false }

-- secret follows schema-bearing keywords and local references once per node.
local function secret(schema: unknown, path: string, root: types.JsonObject, seen: { [unknown]: boolean }): string?
    if type(schema) ~= "table" or seen[schema] then return nil end
    seen[schema] = true
    local s = schema :: types.JsonObject
    if s.format == "password" or s.writeOnly == true then return path end
    local ref = s["$ref"]
    if type(ref) == "string" and (ref :: string):sub(1, 1) == "#" then
        local pointer = (ref :: string):sub(2):gsub("%%(%x%x)", function(hex: string): string
            return string.char(tonumber(hex, 16) :: integer)
        end)
        local target: unknown = root
        if pointer:sub(1, 1) == "/" then
            for part in (pointer:sub(2) .. "/"):gmatch("([^/]*)/") do
                local key = part:gsub("~1", "/"):gsub("~0", "~")
                if type(target) == "table" then
                    local container = target :: { [unknown]: unknown }
                    local index = key:match("^%d+$") and tonumber(key) or nil
                    if type(next(container)) == "number" and index then target = container[index + 1]
                    else target = container[key] end
                else target = nil end
            end
        elseif pointer ~= "" then target = nil end
        local found = secret(target, path .. " -> " .. (ref :: string), root, seen)
        if found then return found end
    end
    for _, keyword in ipairs({ "properties", "patternProperties", "$defs", "definitions", "dependentSchemas", "dependencies" }) do
        if type(s[keyword]) == "table" then
            local entries = s[keyword] :: types.JsonObject
            local names: { string } = {}
            for name in pairs(entries) do names[#names + 1] = name end
            table.sort(names)
            for _, name in ipairs(names) do
                local found = secret(entries[name], path .. "." .. name, root, seen)
                if found then return found end
            end
        end
    end
    for _, keyword in ipairs({ "allOf", "anyOf", "oneOf", "prefixItems" }) do
        if type(s[keyword]) == "table" then
            for i, item in ipairs(s[keyword] :: { unknown }) do
                local found = secret(item, path .. "." .. keyword .. "[" .. i .. "]", root, seen)
                if found then return found end
            end
        end
    end
    for _, keyword in ipairs({ "items", "additionalItems", "additionalProperties", "unevaluatedProperties", "unevaluatedItems", "contains", "propertyNames", "contentSchema", "not", "if", "then", "else" }) do
        local found = secret(s[keyword], path .. "." .. keyword, root, seen)
        if found then return found end
        if keyword == "items" and type(s.items) == "table" then
            for i, item in ipairs(s.items :: { unknown }) do
                local nested = secret(item, path .. "[" .. i .. "]", root, seen)
                if nested then return nested end
            end
        end
    end
    return nil
end

local function identities(id: string, field: string, raw: unknown): ({ string }?, error?)
    if raw == nil then return {}, nil end
    local function malformed(): error
        return failure.invalid(id .. " " .. field .. " must be a list of distinct nonempty ids", { code = "plugin_invalid", field = field })
    end
    if not shape.array_length(raw) then return nil, malformed() end
    local list = raw :: { unknown }
    local seen: { [string]: boolean } = {}
    for _, value in ipairs(list) do
        if type(value) ~= "string" or value == "" or seen[value] then return nil, malformed() end
        seen[value] = true
    end
    return list :: { string }, nil
end

local function invalid_projection(plugin: string, message: string): error
    return errors.new({ kind = errors.INVALID, retryable = false, message = message, details = { code = "plugin_projection_invalid", plugin = plugin, field = "projections" } })
end

local function projection_declarations(plugin: string, raw: unknown): ({ types.PluginProjection }?, error?)
    if raw == nil then return {}, nil end
    if not shape.array_length(raw) then return nil, invalid_projection(plugin, "projections must be a list") end
    local prefix = plugin:match("^(.+:)") or ""
    local out: { types.PluginProjection } = {}
    local kinds: { [string]: boolean } = {}
    for _, value in ipairs(raw :: { unknown }) do
        if type(value) ~= "table" then return nil, invalid_projection(plugin, "projection must be an object") end
        local p = value :: types.JsonObject
        if type(p.kind) ~= "string" or p.kind == "" or kinds[p.kind :: string] then
            return nil, invalid_projection(plugin, "projection kinds must be nonempty and distinct")
        end
        if p.input ~= "state" and p.input ~= "events" then return nil, invalid_projection(plugin, "projection input must be state or events") end
        local revision = type(p.revision) == "number" and math.tointeger(p.revision) or nil
        if not revision or revision < 1 then return nil, invalid_projection(plugin, "projection revision must be a positive integer") end
        local worker = p.worker
        if prefix == "" or (p.kind :: string):sub(1, #prefix) ~= prefix or type(worker) ~= "string" or
            worker:sub(1, #prefix) ~= prefix or #worker == #prefix or #(p.kind :: string) == #prefix then
            return nil, invalid_projection(plugin, "projection kind and worker must belong to the plugin namespace")
        end
        if p.input == "state" and p.events ~= nil then return nil, invalid_projection(plugin, "state input declares no event filter") end
        local events: { string } = {}
        if p.input == "events" then
            if not shape.array_length(p.events) then return nil, invalid_projection(plugin, "projection events must be a list") end
            for _, event in ipairs(p.events :: { unknown }) do
                if type(event) ~= "string" or event == "" then return nil, invalid_projection(plugin, "projection events must be a list of event types") end
                events[#events + 1] = event
            end
        end
        kinds[p.kind :: string] = true
        out[#out + 1] = { kind = p.kind :: string, worker = worker, input = p.input :: string, revision = revision, events = events }
    end
    return out, nil
end

local function tools(plugin: string, raw: unknown): ({ types.PluginTool }?, error?)
    if raw == nil then return {}, nil end
    local invalid_tool = failure.invalid("plugin tools must name distinct ids and declare read or write access",
        { code = "plugin_tool_invalid", plugin = plugin, field = "tools" })
    if not shape.array_length(raw) then return nil, invalid_tool end
    local out: { types.PluginTool } = {}
    local seen: { [string]: boolean } = {}
    for _, item in ipairs(raw :: { unknown }) do
        if type(item) ~= "table" then return nil, invalid_tool end
        local tool = item :: types.JsonObject
        local id, access = tool.id, tool.access
        if type(id) ~= "string" or id == "" or seen[id] or (access ~= "read" and access ~= "write") then
            return nil, invalid_tool
        end
        seen[id] = true
        out[#out + 1] = { id = id, access = access }
    end
    return out, nil
end

local function seam_items(id: string, namespace: string, field: string, raw: unknown): ({ types.JsonObject }?, error?)
    if raw == nil then return {}, nil end
    if shape.array_length(raw) == nil then return nil, failure.invalid(id .. " " .. field .. " must be a list", { code = "plugin_invalid", field = field }) end
    local seen: { [string]: boolean } = {}
    local items: { types.JsonObject } = {}
    for _, value in ipairs(raw :: { unknown }) do
        local item = type(value) == "table" and value :: types.JsonObject or {}
        local seam = item.id
        if type(seam) ~= "string" or type(item.title) ~= "string" or item.title == "" or seen[seam] then
            return nil, failure.invalid(id .. " " .. field .. " must have distinct ids and titles", { code = "plugin_invalid", field = field })
        end
        if seam:match("^([^:?%s]+):[^:?%s]+$") ~= namespace then
            return nil, failure.invalid("plugin describes a foreign seam", { code = "plugin_seam_foreign", plugin = id, seam = seam, field = field })
        end
        seen[seam] = true
        items[#items + 1] = item
    end
    return items, nil
end

local SCOPE_OPS = { eq = true, ["in"] = true, lt = true, lte = true, gt = true, gte = true }
local PLACEMENT_SLOTS = { panel = true, editor = true, link = true, column = true, action = true }
local COMPONENT_TAG = "^[a-z][a-z0-9]*%-[a-z0-9][a-z0-9%-]*$"

function M.scope_params(scope: types.ScopeOption, params: types.ScopeParams): error?
    for name, ops in pairs(params) do
        local filter = scope.filters[name]
        if not filter then return failure.invalid("scope " .. scope.id .. " has no filter " .. tostring(name)) end
        if type(ops) ~= "table" then return failure.invalid("scope filter " .. name .. " takes { op = value }") end
        for op, value in pairs(ops) do
            local allowed = false
            for _, candidate in ipairs(filter.ops) do
                if candidate == op then allowed = true; break end
            end
            if not allowed then return failure.invalid("scope filter " .. name .. " does not take " .. tostring(op)) end
            local list = op == "in" and value or { value }
            local n = shape.array_length(list)
            if not n or n == 0 then return failure.invalid("scope filter " .. name .. " " .. op .. " needs a value") end
            for _, item in ipairs(list :: { unknown }) do
                local valid = filter.type == "text" and type(item) == "string"
                    or filter.type == "integer" and type(item) == "number" and math.tointeger(item) ~= nil
                if not valid then return failure.invalid("scope filter " .. name .. " takes " .. filter.type .. " values") end
            end
        end
    end
    return nil
end

function M.describe(id: string, raw: unknown): (types.Described?, error?)
    if type(raw) ~= "table" or shape.budget(raw, 65536) then
        return nil, failure.invalid("plugin description must be an object of at most 65,536 canonical bytes", { code = "plugin_describe_invalid", plugin = id })
    end
    local canonical = values.canonical(raw)
    if #canonical > 65536 then
        return nil, failure.invalid("plugin description exceeds 65,536 canonical bytes", { code = "plugin_describe_invalid", plugin = id })
    end
    local m = raw :: types.JsonObject
    if m.interface_version ~= 1 then
        return nil, failure.invalid(id .. " requires an unsupported plugin interface version",
            { code = "plugin_interface_version_unsupported", plugin = id })
    end
    for _, field in ipairs({ "title", "attachment", "description", "icon", "category", "settings" }) do
        local value = m[field]
        local required = field == "attachment" or field == "title"
        if (required or value ~= nil) and (type(value) ~= "string" or (required and value == "")) then
            return nil, failure.invalid(id .. " " .. field .. " must be a string", { code = "plugin_invalid", field = field })
        end
    end
    local manifest = m.manifest
    local namespace = id:match("^([^:]+):[^:]+$")
    if not namespace or type(manifest) ~= "string" or manifest == id or manifest:match("^([^:]+):[^:]+$") ~= namespace then
        return nil, failure.invalid("plugin custody manifest must be a distinct id in the plugin binding namespace",
            { code = "plugin_invalid", field = "manifest", plugin = id })
    end
    local requires, rerr = identities(id, "requires", m.requires)
    if rerr or not requires then return nil, rerr end
    local type_items, type_err = seam_items(id, namespace, "types", m.types)
    if type_err or not type_items then return nil, type_err end
    for _, item in ipairs(type_items) do
        if type(item.form) ~= "string" or item.form == "" or (item.functions ~= nil and
            (type(item.functions) ~= "string" or item.functions:match("^([^:?]+):[^:?]+$") ~= namespace)) then
            return nil, failure.invalid("type requires a form and a same-namespace attribute_type binding when functions are declared",
                { code = "plugin_invalid", field = "types", seam = item.id })
        end
        local _, indexes_err = identities(id, "indexes", item.indexes)
        if indexes_err then return nil, indexes_err end
        if item.target ~= nil and type(item.target) ~= "string" then
            return nil, failure.invalid("type target must be a string", { code = "plugin_invalid", field = "types", seam = item.id })
        end
        if item.config_schema ~= nil and (type(item.config_schema) ~= "table" or (item.config_schema :: types.JsonObject).type ~= "object") then
            return nil, failure.invalid("type config_schema must describe an object", { code = "plugin_invalid", field = "types", seam = item.id })
        end
    end
    local check_items, check_err = seam_items(id, namespace, "checks", m.checks)
    if check_err or not check_items then return nil, check_err end
    for _, item in ipairs(check_items) do
        if type(item.revision) ~= "number" or item.revision < 1 or item.revision % 1 ~= 0 then
            return nil, failure.invalid("check revision must be a positive integer", { code = "plugin_invalid", field = "checks", seam = item.id })
        end
    end
    local scope_items, scope_err = seam_items(id, namespace, "scopes", m.scopes)
    if scope_err or not scope_items then return nil, scope_err end
    for _, item in ipairs(scope_items) do
        local access, filters = item.access, item.filters
        if (access ~= "read" and access ~= "write" and access ~= "admin") or type(filters) ~= "table" then
            return nil, failure.invalid("scope requires read, write or admin access and a filter map", { code = "plugin_invalid", field = "scopes", seam = item.id })
        end
        for name, raw_filter in pairs(filters :: { [unknown]: unknown }) do
            local filter = type(raw_filter) == "table" and raw_filter :: types.JsonObject or {}
            local n = shape.array_length(filter.ops)
            if type(name) ~= "string" or not name:match("^[a-z_][a-z0-9_]*$") or #name > 63
                or (filter.type ~= "text" and filter.type ~= "integer") or not n or n == 0 then
                return nil, failure.invalid("scope filters require a name, text or integer type, and operators", { code = "plugin_invalid", field = "scopes", seam = item.id })
            end
            for _, op in ipairs(filter.ops :: { unknown }) do
                if type(op) ~= "string" or not SCOPE_OPS[op] then
                    return nil, failure.invalid("scope filter names an unknown operator", { code = "plugin_invalid", field = "scopes", seam = item.id })
                end
            end
        end
    end
    local schema: types.JsonObject = EMPTY_SCHEMA
    if m.config_schema ~= nil then
        if type(m.config_schema) ~= "table" or (m.config_schema :: types.JsonObject).type ~= "object" then
            return nil, failure.invalid(id .. " config_schema must describe an object", { code = "plugin_invalid", field = "config_schema" })
        end
        schema = m.config_schema :: types.JsonObject
        local leak = secret(schema, "config", schema, {})
        if leak then
            return nil, failure.invalid(id .. " declares secret " .. leak .. "; secrets belong in its attachment or a connection", { code = "plugin_invalid", field = "config_schema" })
        end
    end
    local declarations, perr = projection_declarations(id, m.projections)
    if perr or not declarations then return nil, perr end
    local tool_list, terr = tools(id, m.tools)
    if terr or not tool_list then return nil, terr end
    local link_kinds: { types.LinkKindOption } = {}
    local kinds: { [string]: boolean } = {}
    local raw_links = m.link_kinds == nil and {} or m.link_kinds
    if not shape.array_length(raw_links) then return nil, failure.invalid("link_kinds must be a list", { code = "plugin_invalid", field = "link_kinds" }) end
    for _, raw_link in ipairs(raw_links :: { unknown }) do
        local link = type(raw_link) == "table" and raw_link :: types.JsonObject or {}
        local kind, binding, title = link.kind, link.binding, link.title
        if type(kind) ~= "string" or not kind:match("^[^:%s%c]+$") or
            kind == "asset" or kind == "component" or kind == "product" or kind == "term" or kinds[kind] or
            type(title) ~= "string" or not title:match("%S") then
            return nil, failure.invalid("link kinds must have distinct non-reserved names and titles", { code = "plugin_invalid", field = "link_kinds" })
        end
        if type(binding) ~= "string" or binding:match("^([^:?%s]+):[^:?%s]+$") ~= namespace then
            return nil, failure.invalid("plugin describes a foreign link binding",
                { code = "plugin_seam_foreign", plugin = id, seam = binding, field = "link_kinds" })
        end
        kinds[kind] = true
        link_kinds[#link_kinds + 1] = { kind = kind, binding = binding, title = title }
    end
    local apps, app_err = seam_items(id, namespace, "ui_apps", m.ui_apps)
    if app_err or not apps then return nil, app_err end
    for _, app in ipairs(apps) do
        local page, tag = app.page, app.component
        local valid = page == nil and type(tag) == "string" and tag:match(COMPONENT_TAG) or
            tag == nil and type(page) == "string" and page:sub(1, 1) == "/" and page:sub(1, 2) ~= "//" and not page:match("[\\%s%c?#]")
        if not valid or type(app.icon) ~= "string" or not app.icon:match("%S") or not (app.title :: string):match("%S") then
            return nil, failure.invalid("UI apps require an icon, a title and one local page or component", { code = "plugin_invalid", field = "ui_apps", seam = app.id })
        end
    end
    local packs, pack_err = seam_items(id, namespace, "packs", m.packs)
    if pack_err or not packs then return nil, pack_err end
    for _, pack in ipairs(packs) do
        if type(pack.ui_app) ~= "string" or not pack.ui_app:match("^[^:?%s]+:[^:?%s]+$") then
            return nil, failure.invalid("packs require a UI app id", { code = "plugin_invalid", field = "packs", seam = pack.id })
        end
    end
    local placements = m.placements == nil and {} or m.placements
    if not shape.array_length(placements) then return nil, failure.invalid("placements must be a list", { code = "plugin_invalid", field = "placements" }) end
    for _, raw_placement in ipairs(placements :: { unknown }) do
        local p = type(raw_placement) == "table" and raw_placement :: types.JsonObject or {}
        if type(p.slot) ~= "string" or not PLACEMENT_SLOTS[p.slot] or type(p.tag) ~= "string" or not p.tag:match(COMPONENT_TAG) or
            type(p.title) ~= "string" or not p.title:match("%S") or (p.access ~= "read" and p.access ~= "write" and p.access ~= "admin") or
            (p.order ~= nil and (type(p.order) ~= "number" or not math.tointeger(p.order))) or
            (p.target ~= nil and type(p.target) ~= "string") or (p.type_ref ~= nil and type(p.type_ref) ~= "string") or
            (p.kind ~= nil and type(p.kind) ~= "string") then
            return nil, failure.invalid("placements require a slot, component tag, title and access", { code = "plugin_invalid", field = "placements" })
        end
        local _, aspects_err = identities(id, "placements", p.aspects)
        if aspects_err then return nil, aspects_err end
    end
    local digest, derr = hash.sha256(canonical)
    if derr or not digest then return nil, derr end
    return { id = id, digest = digest, interface_version = 1,
        title = m.title :: string, description = m.description :: string?, icon = m.icon :: string?,
        category = m.category :: string?, settings = m.settings :: string?, attachment = m.attachment :: string, manifest = manifest,
        requires = requires, config_schema = schema, projections = declarations, tools = tool_list,
        types = (type_items :: unknown) :: { types.PluginType }, checks = (check_items :: unknown) :: { types.PluginCheck },
        scopes = (scope_items :: unknown) :: { types.ScopeOption }, link_kinds = link_kinds,
        ui_apps = (apps :: unknown) :: { types.UIApp }, packs = (packs :: unknown) :: { types.Pack },
        placements = placements :: { types.Placement } }, nil
end

function M.config(p: types.Described, app: types.JsonObject?, own: types.JsonObject?): (types.JsonObject?, error?)
    local config: types.JsonObject = {}
    for k, v in pairs(app or {}) do config[k] = v end
    for k, v in pairs(own or {}) do config[k] = v end
    local err = shape.check(shape.tolerant(p.config_schema), config, p.id .. " config")
    if err then
        local field: string? = nil
        local message = tostring(err)
        local required = p.config_schema.required
        if type(required) == "table" then
            for _, name in ipairs(required :: { unknown }) do
                if type(name) == "string" and config[name] == nil then
                    field = name
                    message = "A required plugin setting is missing."
                    break
                end
            end
        end
        return nil, errors.new({ kind = errors.INVALID, retryable = false, message = message,
            details = { code = "plugin_config_invalid", plugin = p.id, field = field } })
    end
    return config, nil
end

function M.stale(intent: types.PluginIntent, plugin: types.Described): boolean
    return intent.active and intent.lifecycle.state ~= "pending" and intent.digest ~= plugin.digest
end

function M.lifecycle_error(err: error): types.PluginLifecycleError
    local detail = err:details() or {}
    return { kind = err:kind(), code = detail.code :: string?, message = tostring(err), field = detail.field :: string?,
        projection = detail.projection :: string?, start_seq = detail.start_seq :: integer?, max_pruned_seq = detail.max_pruned_seq :: integer? }
end

return M
