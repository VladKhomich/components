-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry_values = require("registry_values")
-- Plugin declarations define admission, effective configuration and declared seams.
local failure = require("failure")
local values = require("values")
local shape = require("shape")
local board_schema = require("board_schema")
local types = require("types")

local M = {}

M.INTERFACE_VERSION = 1

local MAX_RESULT_BYTES = 65536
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
        local worker = p.worker
        if type(worker) ~= "string" or not worker:match("^[^:%s]+:[^:%s]+$") then
            return nil, invalid_projection("plugin_projection_invalid", plugin, "plugin workers require an exact entry id")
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
        out[#out + 1] = { kind = p.kind :: string, worker = worker, input = p.input :: string,
            revision = math.tointeger(revision) :: integer, events = events, start_seq = start_seq }
    end
    return out, nil
end

function M.tool_list(plugin: string, raw: unknown): ({ types.PluginTool }?, error?)
    if raw == nil then return {}, nil end
    for key, tool in pairs(type(raw) == "table" and raw :: { [unknown]: unknown } or { raw }) do
        if type(raw) ~= "table" or type(key) ~= "number" or math.tointeger(key) == nil or key < 1 or key > #(raw :: { unknown })
            or type(tool) ~= "table" or type(tool.id) ~= "string" or not tool.id:match("^[^:%s]+:[^:%s]+$")
            or (tool.access ~= "read" and tool.access ~= "write") then
            return nil, errors.new({ kind = errors.INVALID, message = "plugin tools require an exact id and read or write access",
                details = { code = "plugin_tool_invalid", plugin = plugin } })
        end
    end
    return raw :: { types.PluginTool }, nil
end

function M.tool_ids(tools: { types.PluginTool }): { string }
    local ids: { string } = {}
    for _, tool in ipairs(tools) do ids[#ids + 1] = tool.id end
    return ids
end

local function string_list(raw: unknown): { string }?
    if raw == nil then return {} end
    if type(raw) ~= "table" then return nil end
    for index, value in pairs(raw) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #raw
            or type(value) ~= "string" or value == "" then return nil end
    end
    return raw :: { string }
end

local function selections(plugin: string, namespace: string?, key: string, raw: unknown,
    projections: { types.PluginProjection }): ({ types.PluginSelection }?, error?)
    local out: { types.PluginSelection } = table.create(1, 0)
    if raw == nil then return out, nil end
    if type(raw) ~= "table" or #raw > 200 then return nil, invalid(plugin .. " " .. key .. " must be a list of up to 200 bindings") end
    local seen: { [string]: boolean } = {}
    for index, choice in pairs(raw) do
        if type(index) ~= "number" or math.tointeger(index) == nil or index < 1 or index > #raw or type(choice) ~= "table"
            or type(choice.id) ~= "string" or not namespace or choice.id:match("^([^:%s]+):[^:%s]+$") ~= namespace or seen[choice.id] then
            return nil, invalid(plugin .. " " .. key .. " must name distinct bindings in the plugin namespace")
        end
        local id = choice.id
        seen[id] = true
        local access = choice.access or "read"
        local reads = string_list(choice.reads)
        if (access ~= "read" and access ~= "write" and access ~= "admin") or not reads or #reads > 200
            or (choice.filters ~= nil and type(choice.filters) ~= "table") then
            return nil, invalid(id .. " declares invalid access, reads or filters")
        end
        local projection: types.ScopeProjection? = nil
        if choice.projection ~= nil then
            for _, declared in ipairs(projections) do
                if declared.kind == choice.projection then projection = { plugin = plugin, kind = declared.kind }; break end
            end
            if not projection then return nil, invalid_projection("plugin_scope_projection_unknown", plugin, id .. " names an undeclared projection") end
        end
        local name = id:match("([^:]+)$") :: string
        local title = type(choice.title) == "string" and choice.title:match("%S") and choice.title
            or name:gsub("[_%.%-]+", " "):gsub("^%l", string.upper)
        out[#out + 1] = { id = id, title = title, plugin = plugin, access = access, reads = reads,
            description = type(choice.description) == "string" and choice.description or nil,
            filters = choice.filters :: types.JsonObject?, projection = projection }
    end
    return out, nil
end

function M.local_path(path: string): boolean
    return path:sub(1, 1) == "/" and path:sub(1, 2) ~= "//" and not path:match("[\\%s%c?#]")
end

function M.ui_app(id: string, meta: types.JsonObject): types.UIAppOption?
    if not id:match("^[^:%s]+:[^:%s]+$") then return nil end
    if type(meta.title) ~= "string" or not meta.title:match("%S")
        or type(meta.icon) ~= "string" or not meta.icon:match("%S") then return nil end
    local page, component = meta.page, meta.component
    if page ~= nil then
        if component ~= nil or type(page) ~= "string" or not M.local_path(page) then return nil end
    elseif type(component) ~= "string" or not component:match("^[a-z][a-z0-9]*%-[a-z0-9][a-z0-9%-]*$") then
        return nil
    end
    return { id = id, title = meta.title }
end

function M.describe(id: string, raw: unknown): (types.Plugin?, error?, types.JsonObject?)
    if type(raw) ~= "table" then return nil, invalid(id .. " must describe an object") end
    local m = registry_values.canonical(raw) :: types.JsonObject
    local namespace = id:match("^([^:]+):")
    if type(m.manifest) ~= "string" or m.manifest == id or m.manifest:match("^([^:]+):") ~= namespace then
        return nil, invalid(id .. " custody manifest must be in its own namespace")
    end
    if m.attachment_actor ~= nil and (type(m.attachment_actor) ~= "string" or not namespace
        or m.attachment_actor:sub(1, #namespace + 8) ~= "system:" .. namespace .. ".") then
        return nil, invalid(id .. " attachment actor must be owned by the plugin")
    end
    if m.capabilities ~= nil and type(m.capabilities) ~= "table" then return nil, invalid(id .. " capabilities must be an object") end
    local capabilities = (m.capabilities or {}) :: types.JsonObject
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
    for _, field in ipairs({ "title", "description", "icon", "category", "settings_namespace", "attachment" }) do
        if m[field] ~= nil and type(m[field]) ~= "string" then return nil, invalid(id .. " " .. field .. " must be a string") end
    end
    if type(m.attachment) ~= "string" or m.attachment == "" then return nil, invalid(id .. " attachment is required") end
    local requires = string_list(capabilities.requires)
    if not requires then return nil, invalid(id .. " requires must be a list of ids") end
    local field_types, type_err = board_schema.describe_types(id, capabilities.field_types)
    if type_err or not field_types then return nil, type_err, schema end
    local placements = m.placements or {}
    if type(placements) ~= "table" or #placements > 200 then return nil, invalid(id .. " placements must be a bounded list") end
    local guards: { types.AuthoringChoice } = table.create(1, 0)
    local raw_guards = capabilities.guards
    if raw_guards == nil then raw_guards = {} end
    if type(raw_guards) ~= "table" or #raw_guards > 200 then return nil, invalid(id .. " guards are a list of at most 200 bindings") end
    for index, guard in pairs(raw_guards) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #raw_guards or type(guard) ~= "table"
            or type(guard.id) ~= "string" or not namespace or guard.id:match("^([^:%s]+):[^:%s]+$") ~= namespace then
            return nil, invalid(id .. " guards name bindings in the plugin namespace")
        end
        local reads = string_list(guard.reads)
        if not reads or #reads > 200 then return nil, invalid(guard.id .. " reads are a list of at most 200 field codes") end
        local name = guard.id:match("([^:]+)$") :: string
        local title = type(guard.title) == "string" and guard.title:match("%S") and guard.title
            or name:gsub("[_%.%-]+", " "):gsub("^%l", string.upper)
        guards[#guards + 1] = { id = guard.id, title = title, plugin = id, reads = reads,
            description = type(guard.description) == "string" and guard.description or nil }
    end
    local operands = string_list(capabilities.operands)
    if not operands or #operands > 200 then return nil, invalid(id .. " operands must be a bounded list") end
    for _, binding in ipairs(operands) do
        if binding:match("^([^:%s]+):[^:%s]+$") ~= namespace then return nil, invalid(id .. " operands name bindings in the plugin namespace") end
    end
    local apps: { types.UIAppOption } = {}
    local raw_apps = capabilities.ui_apps or {}
    if type(raw_apps) ~= "table" or #raw_apps > 200 then return nil, invalid(id .. " UI apps must be a bounded list") end
    for index, value in pairs(raw_apps) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #raw_apps or type(value) ~= "table"
            or type(value.id) ~= "string" or value.id:match("^([^:%s]+):[^:%s]+$") ~= namespace then
            return nil, invalid(id .. " UI apps must belong to the plugin namespace")
        end
        local app = M.ui_app(value.id, value)
        if app then apps[#apps + 1] = app end
    end
    local preparers: { string } = {}
    local raw_preparers = capabilities.preparers or {}
    if type(raw_preparers) ~= "table" or #raw_preparers > 200 then return nil, invalid(id .. " preparers must be a bounded list") end
    for index, preparer in pairs(raw_preparers) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #raw_preparers or type(preparer) ~= "table"
            or type(preparer.id) ~= "string" or preparer.id:match("^([^:%s]+):[^:%s]+$") ~= namespace then
            return nil, invalid(id .. " preparers name bindings in the plugin namespace")
        end
        preparers[#preparers + 1] = preparer.id
    end
    local declared_tools, terr = M.tool_list(id, capabilities.tools)
    if terr then return nil, terr end
    local packs = capabilities.packs or {}
    if type(packs) ~= "table" or #packs > 200 then return nil, invalid(id .. " packs must be a bounded list"), schema end
    for index, pack in pairs(packs) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #packs or type(pack) ~= "table"
            or type(pack.id) ~= "string" or pack.id:match("^([^:%s]+):[^:%s]+$") ~= namespace then
            return nil, invalid(id .. " packs must belong to the plugin namespace"), schema
        end
    end
    local declared, perr = projections(id, capabilities.projections)
    if perr or not declared then return nil, perr, schema end
    local scopes, scope_err = selections(id, namespace, "scopes", capabilities.scopes, declared)
    if scope_err or not scopes then return nil, scope_err, schema end
    local search_resolvers, search_err = selections(id, namespace, "search_resolvers", capabilities.search_resolvers, declared)
    if search_err or not search_resolvers then return nil, search_err, schema end
    return { id = id, manifest = m.manifest :: string, attachment = m.attachment :: string,
        attachment_actor = m.attachment_actor :: string?, interface_version = M.INTERFACE_VERSION,
        title = m.title :: string?, description = m.description :: string?, icon = m.icon :: string?, category = m.category :: string?,
        settings = m.settings_namespace :: string?, config_schema = schema, requires = requires, field_types = field_types, placements = placements :: { types.JsonObject }, operands = operands, ui_apps = apps, guards = guards, scopes = scopes, search_resolvers = search_resolvers,
        tools = declared_tools :: { types.PluginTool }, projections = declared, preparers = preparers,
        packs = packs :: { types.PackDefinition } }, nil
end

function M.validate_guards(compiled: types.Compiled, admit: (string) -> (types.AuthoringChoice?, error?)): error?
    for _, process in ipairs(compiled.processes) do
        local function check(ids: { string }?): error?
            for _, id in ipairs(ids or {}) do
                local guard, err = admit(id)
                if err or not guard then return err end
                for _, code in ipairs(guard.reads) do
                    local found = false
                    for _, f in ipairs(compiled.fields) do if f.code == code then found = true end end
                    if not found then return failure.invalid("guard reads unknown field " .. code, { code = "guard_field_unknown" }) end
                end
            end
            return nil
        end
        for _, state in ipairs(process.states) do
            local err = check(state.invariants)
            if err then return err end
        end
        for _, transition in ipairs(process.transitions) do
            local err = check(transition.guards)
            if err then return err end
        end
    end
    return nil
end

local function invalid_guard(message: string): error
    return errors.new({ kind = errors.UNAVAILABLE, message = message, details = { code = "guard_result_invalid" } })
end

function M.guard_result(answer: unknown): (types.GuardResult?, error?)
    if type(answer) ~= "table" or type(answer.allow) ~= "boolean" or type(answer.findings) ~= "table" or #answer.findings > 64 then
        return nil, invalid_guard("guard returns allow and bounded findings")
    end
    local bytes = 0
    for key, finding in pairs(answer.findings) do
        if type(key) ~= "number" or math.tointeger(key) == nil or key < 1 or key > #answer.findings then
            return nil, invalid_guard("guard findings are a list")
        end
        if type(finding) ~= "table" or type(finding.code) ~= "string" or type(finding.message) ~= "string"
            or (finding.field ~= nil and type(finding.field) ~= "string") then
            return nil, invalid_guard("guard finding requires code and message and may name a field")
        end
        for name in pairs(finding) do
            if name ~= "code" and name ~= "message" and name ~= "field" then
                return nil, invalid_guard("guard finding contains an unknown property")
            end
        end
        bytes = bytes + #finding.code + #finding.message + #(finding.field or "")
        if bytes > MAX_RESULT_BYTES then return nil, invalid_guard("guard findings hold at most 64 KB") end
    end
    if #values.canonical(answer.findings) > MAX_RESULT_BYTES then
        return nil, invalid_guard("guard findings hold at most 64 KB")
    end
    return answer :: types.GuardResult, nil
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

function M.operand_result(answer: unknown): error?
    local function invalid(message: string): error
        return errors.new({ kind = errors.INVALID, message = message, details = { code = "operand_result_invalid" } })
    end
    local remaining = 4096
    local active: { [table]: boolean } = {}
    local concrete: (unknown, integer) -> error?
    function concrete(value: unknown, depth: integer): error?
        remaining = remaining - 1
        if remaining < 0 or depth > 16 then return invalid("operand result exceeds its structural bound") end
        local kind = type(value)
        if kind == "number" then
            if value ~= value or value == math.huge or value == -math.huge then return invalid("operand numbers are finite") end
        elseif kind == "table" then
            local object = value :: table
            if active[object] then return invalid("operand results are acyclic") end
            active[object] = true
            local members, numeric = 0, false
            for key, member in pairs(value :: { [unknown]: unknown }) do
                members = members + 1
                if type(key) == "string" then
                    if key:sub(1, 1) == "$" then return invalid("operand returns concrete values") end
                elseif type(key) == "number" and math.tointeger(key) ~= nil and key >= 1 and key <= #object then numeric = true
                else return invalid("operand results are JSON values") end
                local err = concrete(member, depth + 1)
                if err then return err end
            end
            if members > 1000 or (numeric and members ~= #object) then return invalid("operand collections hold at most 1000 members") end
            active[object] = nil
        elseif kind ~= "string" and kind ~= "boolean" then return invalid("operand returns a concrete value") end
        return nil
    end
    local err = concrete(answer, 1)
    if err then return err end
    if #values.canonical(answer) > MAX_RESULT_BYTES then return invalid("operand result holds at most 64 KB") end
    return nil
end

return M
