-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local formula = require("formula")
-- Schema declarations compile into the Work model and its indexes.
local hash = require("hash")
local consts = require("consts")
local values = require("values")
local process = require("process")
local types = require("types")
local shape = require("shape")
local rollup = require("rollup")

local predicates = require("predicates")
local policy = require("policy")
local access_rules = require("access_rules")

local fields_validator = require("fields")
local M = {}

local function invalid(message: string, details: types.JsonObject?): error
    local d: types.JsonObject = details or {}
    d.code = d.code or "invalid_schema"
    return errors.new({ kind = errors.INVALID, message = message, details = d })
end

local function valid_id(id: unknown): boolean
    return type(id) == "string" and id:match(consts.ID_PATTERN) ~= nil and #id <= 40
end

-- model indexes a compiled schema.
function M.model(compiled: types.Compiled): types.Model
    local m: types.Model = { compiled = compiled, fields = {}, by_id = {}, item_types = {}, relations = {}, processes = {} }
    for _, f in ipairs(compiled.fields) do
        m.fields[f.code] = f
        m.by_id[f.id] = f
    end
    for _, t in ipairs(compiled.item_types) do m.item_types[t.id] = t end
    for _, r in ipairs(compiled.relation_types) do m.relations[r.id] = r end
    for _, p in ipairs(compiled.processes) do m.processes[p.id] = p end
    return m
end

function M.describe_types(plugin: string, raw: unknown): ({ types.FieldTypeOption }?, error?)
    if raw == nil then return {}, nil end
    if type(raw) ~= "table" or #raw > 200 then return nil, invalid("field types must be a bounded list", { code = "unknown_type" }) end
    local out: { types.FieldTypeOption } = {}
    local namespace = plugin:match("^([^:]+):")
    for key, field in pairs(raw) do
        if type(key) ~= "number" or math.tointeger(key) == nil or key < 1 or key > #raw or type(field) ~= "table" then
            return nil, invalid("field types must be a list", { code = "unknown_type" })
        end
        local id = field.id
        if type(id) ~= "string" or id:match("^([^:%s]+):[^:%s]+$") ~= namespace then
            return nil, invalid("field type must belong to its plugin namespace", { code = "plugin_seam_foreign", plugin = plugin })
        end
        if field.normalize ~= nil or field.validate ~= nil then
            return nil, invalid("field types take no normalize or validate callbacks", { code = "plugin_type_callbacks_unsupported" })
        end
        if type(field.form) ~= "string" or not consts.FORMS[field.form]
            or (field.config_schema ~= nil and (type(field.config_schema) ~= "table" or field.config_schema.type ~= "object")) then
            return nil, invalid("field type needs a valid form and optional object config schema", { code = "unknown_type", type = id })
        end
        if field.indexes ~= nil then
            if type(field.indexes) ~= "table" then return nil, invalid("field type indexes must be a list", { code = "unknown_type" }) end
            for index, name in pairs(field.indexes) do
                if type(index) ~= "number" or math.tointeger(index) == nil or index < 1 or index > #field.indexes
                    or type(name) ~= "string" or not consts.INDEXES[name] then
                    return nil, invalid("field type indexes name supported indexes", { code = "unknown_type" })
                end
            end
        end
        out[#out + 1] = { id = id, title = type(field.title) == "string" and field.title or "Custom field type",
            form = field.form, indexes = field.indexes :: { string }?, config_schema = field.config_schema :: types.JsonObject? }
    end
    return out, nil
end

function M.plugin_types(plugins: { [string]: types.Plugin }): ({ [string]: types.FieldTypeOption }?, error?)
    local by_id: { [string]: types.FieldTypeOption } = {}
    for _, plugin in pairs(plugins) do
        for _, descriptor in ipairs(plugin.field_types) do
            if by_id[descriptor.id] then
                return nil, invalid("multiple declarations of field type " .. descriptor.id, { code = "plugin_seam_conflict", type = descriptor.id })
            end
            by_id[descriptor.id] = descriptor
        end
    end
    return by_id, nil
end

local function form_of(decl: types.FieldDecl, in_use: boolean, checks: types.PluginChecks): (string?, string?, error?)
    local kind = decl.type
    if kind ~= nil then
        local form = consts.KINDS[kind]
        if not form then
            if not kind:find(":", 1, true) then return nil, nil, invalid("unknown field type " .. kind, { field = decl.code }) end
            local descriptor = checks.field_types[kind]
            if not descriptor then return nil, nil, checks.inactive_type(kind, in_use) end
            if decl.form and decl.form ~= descriptor.form then return nil, nil, invalid("field form differs from its declared type") end
            if decl.index and decl.index ~= "none" and descriptor.indexes then
                local allowed = false
                for _, index in ipairs(descriptor.indexes) do if index == decl.index then allowed = true; break end end
                if not allowed then return nil, nil, invalid("field type refuses this index") end
            end
            if descriptor.config_schema then
                local config_err = shape.check(shape.tolerant(descriptor.config_schema), decl.config or {}, "field config")
                if config_err then return nil, nil, config_err end
            end
            return kind, descriptor.form, nil
        end
        if kind == "rollup" or kind == "formula" then
            if not decl.form or not consts.FORMS[decl.form] then return nil, nil, invalid(kind .. " needs a result form") end
            return kind, decl.form, nil
        end
        if decl.form ~= nil and decl.form ~= form then return nil, nil, invalid("field " .. decl.code .. " of type " .. kind .. " has form " .. form) end
        return kind, form, nil
    end
    if decl.form == nil or not consts.FORMS[decl.form] then
        return nil, nil, invalid("field " .. decl.code .. " needs a type or a form", { field = decl.code })
    end
    return "value", decl.form, nil
end

local function compile_options(decl: types.FieldDecl): ({ types.Option }?, error?)
    local out: { types.Option } = {}
    local seen: { [string]: boolean } = {}
    local source = (decl.options or {})
    if #source == 0 then return nil, invalid("option field " .. decl.code .. " declares no options", { field = decl.code }) end
    for i, o in ipairs(source) do
        if type(o.id) ~= "string" or o.id == "" then return nil, invalid("option of " .. decl.code .. " needs an id", { field = decl.code }) end
        if seen[o.id] then return nil, invalid("duplicate option " .. o.id .. " on " .. decl.code, { field = decl.code }) end
        if o.category ~= nil and not consts.CATEGORIES[o.category] then
            return nil, invalid("option " .. o.id .. " has unknown category " .. tostring(o.category), { field = decl.code })
        end
        seen[o.id] = true
        out[#out + 1] = { id = o.id, label = o.label or o.id, color = o.color, order = o.order or i, category = o.category }
    end
    return out, nil
end

local NUMBER_FORMS = { int = true, dec = true, quantity = true }

local function compile_field(decl: types.FieldDecl, id: integer, in_use: boolean, checks: types.PluginChecks): (types.Field?, error?)
    if type(decl.code) ~= "string" or not valid_id(decl.code) then return nil, invalid("field code must match " .. consts.ID_PATTERN) end
    if decl.title ~= nil then
        if not decl.title:find("%S") then return nil, invalid("field title must be nonblank", { code = "field_title_blank", field = decl.code }) end
        if #decl.title > 255 then return nil, invalid("field title exceeds 255 bytes", { code = "field_title_too_long", field = decl.code }) end
    end
    local kind, form, kerr = form_of(decl, in_use, checks)
    if kerr or not kind or not form then return nil, kerr end
    local cardinality = decl.cardinality or "one"
    if not consts.CARDINALITIES[cardinality] then return nil, invalid("field " .. decl.code .. " has unknown cardinality " .. tostring(cardinality), { field = decl.code }) end
    local index = decl.index or "none"
    if not consts.INDEXES[index] then return nil, invalid("field " .. decl.code .. " has unknown index " .. tostring(index), { field = decl.code }) end
    if index == "number" and not NUMBER_FORMS[form] and kind ~= "option" then
        return nil, invalid("field " .. decl.code .. " cannot index by number", { field = decl.code })
    end
    if form == "record" and index ~= "none" then return nil, invalid("field " .. decl.code .. " has no record equality index", { field = decl.code }) end
    local config: types.FieldConfig = decl.config or {}
    if kind == "principal" then config = { target = consts.PRINCIPAL_TARGET } end
    if kind == "item" then
        if config.item_type ~= nil and not valid_id(config.item_type) then
            return nil, invalid("item reference config.item_type must be an item type id", { code = "invalid_field_config", field = decl.code })
        end
        local states = config.item_states
        if states ~= nil then
            if type(states) ~= "table" or #states == 0 or #states > consts.LIMITS.states then
                return nil, invalid("item reference config.item_states lists allowed target states", { code = "invalid_field_config", field = decl.code })
            end
            local seen: { [string]: boolean } = {}
            for _, state in ipairs(states) do
                if not valid_id(state) or seen[state] then
                    return nil, invalid("item reference config.item_states contains distinct state ids", { code = "invalid_field_config", field = decl.code })
                end
                seen[state] = true
            end
        end
        config = { target = consts.ITEM_TARGET, item_type = config.item_type, item_states = states }
    end
    if kind == "formula" and type(decl.expression) ~= "string" then return nil, invalid("formula requires an expression", { code = "formula_invalid", field = decl.code }) end
    if kind == "rich_text" and config.format ~= "json" then return nil, invalid("rich_text declares config.format json", { code = "rich_text_format", field = decl.code }) end
    if (kind == "rank" or kind == "rich_text") and cardinality ~= "one" then return nil, invalid(kind .. " is a single field value") end
    local config_err = fields_validator.config(form, config)
    if config_err then return nil, config_err end
    local options: { types.Option }? = nil
    if kind == "option" then
        local oerr: error?
        options, oerr = compile_options(decl)
        if oerr then return nil, oerr end
    elseif decl.options ~= nil then
        return nil, invalid("field " .. decl.code .. " declares options but is not an option field", { field = decl.code })
    end
    if kind == "counter" and cardinality ~= "one" then return nil, invalid("counter field " .. decl.code .. " is a single value", { field = decl.code }) end
    local computed: { expression: string, depends: { integer } }? = nil
    if kind == "formula" then computed = { expression = decl.expression :: string, depends = {} } end
    return { formula = computed, access = decl.access, id = id, code = decl.code, title = decl.title, type = kind, form = form, cardinality = cardinality, config = config, options = options,
        index = index, track = decl.track == true, intervals = decl.intervals == true, transition_only = decl.transition_only }, nil
end

local function compile_fields(prev: types.Compiled?, decl: types.Declaration, checks: types.PluginChecks): ({ types.Field }?, integer?, integer?, error?)
    local sources = (decl.fields or {})
    if #sources > consts.LIMITS.fields then return nil, nil, nil, invalid("a board declares at most " .. consts.LIMITS.fields .. " fields") end
    local prev_by_id: { [integer]: types.Field } = {}
    local prev_by_key: { [string]: types.Field } = {}
    for _, f in ipairs(prev and prev.fields or {}) do
        prev_by_id[f.id] = f
        prev_by_key[f.code] = f
    end
    local next_id = prev and prev.next_field_id or 1
    local out: { types.Field } = {}
    local ids: { [integer]: boolean } = {}
    local counter: integer? = nil
    local indexed = 0
    for _, fd in ipairs(sources) do
        local id: integer
        if fd.id ~= nil then
            if not prev_by_id[fd.id] then return nil, nil, nil, invalid("field id " .. tostring(fd.id) .. " is not declared on this board") end
            id = fd.id
        elseif type(fd.code) == "string" and prev_by_key[fd.code] ~= nil then
            id = (prev_by_key[fd.code] :: types.Field).id
        else
            id = next_id
            next_id = next_id + 1
        end
        local previous = prev_by_id[id]
        local field, ferr = compile_field(fd, id, previous ~= nil and previous.type == fd.type, checks)
        if ferr or not field then return nil, nil, nil, ferr end
        if ids[field.id] then return nil, nil, nil, invalid("field id " .. field.id .. " is declared twice") end
        ids[field.id] = true
        if field.index ~= "none" then indexed = indexed + 1 end
        if indexed > 60 then return nil, nil, nil, invalid("a board declares at most 60 indexed fields", { code = "index_limit", limit = 60 }) end
        if field.type == "counter" then
            if counter then return nil, nil, nil, invalid("a board declares at most one counter field") end
            counter = field.id
        end
        out[#out + 1] = field
    end
    table.sort(out, function(a: types.Field, b: types.Field): boolean return a.id < b.id end)
    return out, next_id, counter, nil
end

-- A process keeps its generation only while its codes still bind to the same field IDs.
local function same_process_fields(p: types.Process, before: { [string]: types.Field }, after: { [string]: types.Field }): (boolean, error?)
    local used: { [string]: boolean } = {}
    for _, code in ipairs(process.fields_used(p)) do used[code] = true end
    for _, state in ipairs(p.states) do
        for _, timer in ipairs(state.timers or {}) do
            if timer.at_field then used[timer.at_field] = true end
            if timer.by then used[timer.by] = true end
        end
        local release = state.release_when
        local source = release and release.approvals and release.approvals.from or state.awaiting
        if source and source.field then used[source.field] = true end
        local _, err = predicates.inspect(release and release.when, used, 1)
        if err then return false, err end
    end
    for _, transition in ipairs(p.transitions) do
        local _, err = predicates.inspect(transition.when, used, 1)
        if err then return false, err end
    end
    for code in pairs(used) do
        if (before[code] and before[code].id) ~= (after[code] and after[code].id) then return false end
    end
    return true
end

local function compile_processes(prev: types.Compiled?, decl: types.Declaration, by_key: { [string]: types.Field }, generation: integer): ({ types.Process }?, error?)
    local held: { [string]: types.Process } = {}
    for _, p in ipairs(prev and prev.processes or {}) do held[p.id] = p end
    local before: { [string]: types.Field } = {}
    for _, f in ipairs(prev and prev.fields or {}) do before[f.code] = f end
    local out: { types.Process } = {}
    for _, d in ipairs((decl.processes or {})) do
        local p, perr = process.compile(d, by_key, held[d.id], generation)
        if perr or not p then return nil, perr end
        if p.generation ~= generation then
            local same, err = same_process_fields(p, before, by_key)
            if err then return nil, err end
            if not same then p.generation = generation end
        end
        out[#out + 1] = p
    end
    return out, nil
end

local function compile_item_types(decl: types.Declaration, fields: { [string]: types.Field }, processes: { [string]: boolean }): ({ types.ItemType }?, error?)
    local sources = (decl.item_types or {})
    if #sources > consts.LIMITS.item_types then return nil, invalid("a board declares at most " .. consts.LIMITS.item_types .. " item types") end
    local declared: { [string]: boolean } = {}
    for _, t in ipairs(sources) do declared[tostring(t.id)] = true end
    local out: { types.ItemType } = {}
    for _, t in ipairs(sources) do
        if not valid_id(t.id) then return nil, invalid("item type id must match " .. consts.ID_PATTERN) end
        if not processes[t.process] then return nil, invalid("item type " .. t.id .. " names unknown process " .. tostring(t.process), { item_type = t.id }) end
        local listed_fields = (t.fields or {})
        local in_type: { [string]: boolean } = {}
        for _, key in ipairs(listed_fields) do
            if not fields[key] then return nil, invalid("item type " .. t.id .. " lists unknown field " .. tostring(key), { item_type = t.id }) end
            in_type[key] = true
        end
        for _, key in ipairs((t.inherit or {})) do
            if not in_type[key] then return nil, invalid("item type " .. t.id .. " inherits " .. tostring(key) .. " which it does not carry", { item_type = t.id }) end
            if fields[key].type == "counter" or fields[key].type == "rollup" or fields[key].type == "rank" or fields[key].type == "formula" then return nil, invalid("a counter field cannot be inherited", { item_type = t.id }) end
            if fields[key].transition_only then return nil, invalid("a transition-only field cannot be inherited", { item_type = t.id, field = tostring(key) }) end
        end
        for _, parent in ipairs((t.parent_types or {})) do
            if parent ~= false and not declared[parent] then return nil, invalid("item type " .. t.id .. " names unknown parent type " .. tostring(parent), { item_type = t.id }) end
        end
        if t.move_children ~= nil and t.move_children ~= "move" and t.move_children ~= "refuse" then
            return nil, invalid("move_children takes move or refuse", { code = "move_children_invalid", item_type = t.id })
        end
        out[#out + 1] = { id = t.id, title = t.title or t.id, process = t.process, parent_types = (t.parent_types or {}),
            fields = listed_fields, inherit = (t.inherit or {}), move_children = t.move_children or "move" }
    end
    return out, nil
end

local function endpoint_types(relation: string, field: string, list: { string }?, local_types: { [string]: boolean }?): ({ string }?, error?)
    if list == nil then return nil, nil end
    local details: types.JsonObject = { code = "relation_endpoint_types", relation = relation, field = field }
    if #list < 1 or #list > consts.LIMITS.item_types then
        return nil, invalid(field .. " must list between 1 and " .. tostring(consts.LIMITS.item_types) .. " item types", details)
    end
    local seen: { [string]: boolean } = {}
    local sorted: { string } = {}
    for _, id in ipairs(list) do
        if not valid_id(id) or seen[id] or (local_types and not local_types[id]) then
            return nil, invalid(field .. " contains an invalid, duplicate or unknown item type: " .. tostring(id), details)
        end
        seen[id] = true
        sorted[#sorted + 1] = id
    end
    table.sort(sorted)
    return sorted, nil
end

local function compile_relations(decl: types.Declaration, item_types: { types.ItemType }): ({ types.Relation }?, error?)
    local out: { types.Relation } = {}
    local local_types: { [string]: boolean } = {}
    for _, item_type in ipairs(item_types) do local_types[item_type.id] = true end
    for _, r in ipairs((decl.relation_types or {})) do
        if not valid_id(r.id) then return nil, invalid("relation type id must match " .. consts.ID_PATTERN) end
        local cardinality = r.cardinality or "many"
        if cardinality ~= "one" and cardinality ~= "many" then return nil, invalid("relation " .. r.id .. " has unknown cardinality " .. tostring(cardinality)) end
        if r.symmetric and (r.from_types or r.to_types) then
            return nil, invalid("symmetric relations cannot declare directional endpoint types", { code = "relation_endpoint_types", relation = r.id })
        end
        local from_types, ferr = endpoint_types(r.id, "from_types", r.from_types, local_types)
        if ferr then return nil, ferr end
        local to_types, terr = endpoint_types(r.id, "to_types", r.to_types)
        if terr then return nil, terr end
        out[#out + 1] = { id = r.id, outward = r.outward or r.id, inward = r.inward or r.id, cardinality = cardinality,
            symmetric = r.symmetric == true, from_types = from_types, to_types = to_types }
    end
    return out, nil
end

-- process_fields_carried refuses an item type that runs a process over fields it does not carry.
local function process_fields_carried(processes: { types.Process }, item_types: { types.ItemType }): error?
    local used: { [string]: { string } } = {}
    for _, p in ipairs(processes) do used[p.id] = process.fields_used(p) end
    for _, t in ipairs(item_types) do
        local carries: { [string]: boolean } = {}
        for _, key in ipairs(t.fields) do carries[key] = true end
        for _, key in ipairs(used[t.process] or {}) do
            if not carries[key] then
                return invalid("item type " .. t.id .. " runs process " .. t.process .. ", which uses field " .. key .. " the type does not carry",
                    { item_type = t.id, field = key })
            end
        end
    end
    return nil
end

-- valid_prefix reports whether text is an item key prefix.
function M.valid_prefix(text: unknown): boolean
    return type(text) == "string" and #text >= consts.KEY_PREFIX_MIN and #text <= consts.KEY_PREFIX_MAX
        and text:match(consts.KEY_PREFIX_PATTERN) ~= nil
end

-- compile turns a declaration into the model of the given generation, keeping the ids of the fields prev
-- already holds. It checks meaning; the contract checked shape.
function M.compile(prev: types.Compiled?, decl: types.Declaration, generation: integer, chosen: { types.PluginDecl }, checks: types.PluginChecks, defaults: types.JsonObject): (types.Compiled?, error?)
    if not M.valid_prefix(decl.key_prefix) then
        return nil, invalid("key_prefix must be " .. consts.KEY_PREFIX_MIN .. " to " .. consts.KEY_PREFIX_MAX .. " characters of A-Z and 0-9, starting with a letter")
    end
    local fields, next_id, counter, ferr = compile_fields(prev, decl, checks)
    if ferr or not fields or not next_id then return nil, ferr end
    local by_key: { [string]: types.Field } = {}
    for _, f in ipairs(fields) do by_key[f.code] = f end
    local processes, perr = compile_processes(prev, decl, by_key, generation)
    if perr or not processes then return nil, perr end
    local process_ids: { [string]: boolean } = {}
    for _, p in ipairs(processes) do process_ids[p.id] = true end
    local item_types, terr = compile_item_types(decl, by_key, process_ids)
    if terr or not item_types then return nil, terr end
    local carried = process_fields_carried(processes, item_types)
    if carried then return nil, carried end
    local relations, rerr = compile_relations(decl, item_types)
    if rerr or not relations then return nil, rerr end
    local formula_err = formula.compile(fields)
    if formula_err then return nil, formula_err end
    local rollup_err = rollup.compile(fields, decl, relations)
    if rollup_err then return nil, rollup_err end
    local seen_scopes: { [string]: boolean } = {}
    for _, id in ipairs(decl.scopes or {}) do
        if seen_scopes[id] then
            return nil, errors.new({ kind = errors.INVALID, message = "scope must be adopted once: " .. id,
                details = { code = "plugin_scope_duplicate", scope = id } })
        end
        seen_scopes[id] = true
    end
    local effective_policy, policy_err = policy.effective(defaults, decl.policy)
    if policy_err or not effective_policy then return nil, policy_err end
    local states: { [string]: boolean } = {}
    for _, process in ipairs(processes) do
        for _, state in ipairs(process.states) do states[state.id] = true end
    end
    for state in pairs(effective_policy.wip or {}) do
        if not states[state] then
            return nil, errors.new({ kind = errors.INVALID, message = "WIP policy names unknown state " .. state,
                details = { code = "wip_state_unknown", state = state } })
        end
    end
    local compiled: types.Compiled = { visibility = decl.visibility, key_prefix = decl.key_prefix :: string, fields = fields, item_types = item_types, relation_types = relations,
        processes = processes, plugins = chosen, scopes = decl.scopes or {}, policy = effective_policy, policy_overrides = decl.policy or {}, next_field_id = next_id, counter_field = counter }
    local transition_err = checks.preparers(compiled)
    if transition_err then return nil, transition_err end
    local seam_err = checks.guards(compiled)
    if seam_err then return nil, seam_err end
    local access_err = access_rules.validate(compiled)
    if access_err then return nil, access_err end
    for _, id in ipairs(compiled.scopes or {}) do
        local err = checks.scope(compiled, id)
        if err then return nil, err end
    end
    local predicate_err = predicates.validate(compiled, checks.predicate)
    if predicate_err then return nil, predicate_err end
    return compiled, nil
end

-- digest identifies a compiled schema.
function M.digest(compiled: types.Compiled): string
    return tostring(hash.sha256(values.canonical(compiled)))
end

return M
