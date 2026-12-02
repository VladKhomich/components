-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local schema_repo = require("schema_repo")
local item_index = require("item_index")
local link_repo = require("link_repo")
local attachment_identity = require("attachment_identity")
local component = require("component")
local funcs = require("funcs")
local storage = require("storage")
local consts = require("consts")
local clock = require("clock")
local graph_repo = require("graph_repo")
local schema = require("schema")
local search = require("search")
local scopes = require("scopes")
local guards = require("guards")
local predicates = require("predicates")
local preparers = require("preparers")
local operands = require("operands")
local declaration = require("declaration")
local changes = require("changes")
local field_removals = require("field_removals")
local failure = require("failure")
local domain = require("domain")
local types = require("types")
local plugin_schema = require("plugin_schema")
local plugins = require("plugins")
local defaults = require("defaults")
local plugin_rows = require("plugin_rows")
local fields = require("fields")
local peers = require("peers")
local values = require("values")
local layout = require("layout")
local limits = require("limits")

local M = {}

-- Initial pack admission uses the same snapshot as its schema head expectation.
function M.check_pack_install(db: storage.Database, board_id: string, board: domain.Board?): error?
    if not board or board.pack then return nil end
    local occupied, err = item_index.has_items(db, board_id)
    if err then return err end
    if occupied then
        return errors.new({ kind = errors.INVALID, message = "pack installation requires an empty unprovenanced board",
            details = { code = "pack_requires_empty_board" } })
    end
    return nil
end

-- migrating reports whether the generation changes the definition of a follow process the board already ran.
local function migrating(board: domain.Board?, compiled: domain.Compiled, generation: integer): boolean
    if not board then return false end
    for _, p in ipairs(compiled.processes) do
        if p.migration == "follow" and p.generation == generation and board.model.processes[p.id] then return true end
    end
    return false
end

-- A type constraint can retain an item's stored field ID and references when
-- every non-cleared member already points to a visible item of the required type.
local function references_match(field: domain.Field, target_type: string, item: domain.Item, cache: { [string]: boolean },
    deadline: domain.Deadline): (boolean, error?)
    local stored = fields.value(field, item)
    if stored == nil then return true, nil end
    for _, member in ipairs(values.members(fields.shape(field), stored)) do
        if type(member) ~= "table" then return false, nil end
        local ref = (member :: domain.Ref).ref
        if type(ref) ~= "table" or ref[1] ~= consts.ITEM_TARGET or type(ref[2]) ~= "string" then return false, nil end
        local board_id, item_id = ref[2]:match("^([^/]+)/(.+)$")
        if not board_id or not item_id then return false, nil end
        local key = target_type .. ":" .. ref[2]
        if cache[key] == nil then
            if clock.passed(deadline, time.now()) then
                return false, errors.new({ kind = errors.TIMEOUT, message = "schema validation deadline passed", details = { code = "schema_validation_deadline" } })
            end
            local matches, err = peers.visible(board_id, item_id, target_type)
            if err then return false, err end
            cache[key] = matches
        end
        if not cache[key] then return false, nil end
    end
    return true, nil
end

local function compile_schema(db: storage.Database, board_id: string, generation: integer, snapshot: types.SchemaSnapshot,
    effective: domain.Declaration, request: domain.SchemaRequest): ({ compiled: domain.Compiled, config_changes: { domain.SchemaChange } }?, error?)
    local current = snapshot.board and snapshot.board.compiled
    local configured, config_err = plugin_rows.list(db, board_id)
    if config_err then return nil, config_err end
    local config_changes: { domain.SchemaChange } = {}
    local configs: { [string]: domain.JsonObject } = {}
    local listed: { [string]: boolean } = {}
    for _, entry in ipairs(effective.plugins or {}) do listed[entry.use] = true end
    for _, row in ipairs(configured or {}) do
        if row.active then
            configs[row.plugin] = row.config
        elseif listed[row.plugin] and row.revision > row.applied_revision then
            local cleanup_pending = true
            if row.phase == "detached" then
                local previous, read_err = component.list_system({ component_ids = { row.attachment_id }, include = { meta = false }, limit = 1 })
                if read_err then return nil, read_err :: error end
                cleanup_pending = previous == nil or previous[1] ~= nil
            end
            if cleanup_pending then
                return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "The previous plugin attachment is being removed.",
                    details = { code = "cleanup_pending", plugin = row.plugin } })
            end
        end
    end
    for id, config in pairs(request.plugin_configs or {}) do
        if not listed[id] then return nil, failure.invalid("configuration names an unlisted plugin", { code = "plugin_unlisted" }) end
        if configs[id] and not values.equal(configs[id], config) then
            config_changes[#config_changes + 1] = { what = "plugin.config", class = "cosmetic", code = id }
        end
        configs[id] = config
    end
    if request.declaration.plugins ~= nil or next(request.plugin_configs or {}) ~= nil then
        local previous = snapshot.declaration
        local resolved, err = plugins.compile(effective.plugins, defaults.namespace, configs, board_id, previous and previous.plugins)
        if err then return nil, err end
        effective.plugins = resolved
        for _, plugin in ipairs(effective.plugins or {}) do plugin.attachment_kind = nil end
    end
    local removal_err = plugin_schema.check_removal(effective, current)
    if removal_err then return nil, removal_err end
    local composed, owners, compose_err = plugin_schema.compose(effective, current)
    if compose_err or not composed or not owners then return nil, compose_err end
    local settings, setting_err = defaults.read()
    if setting_err or not settings then return nil, setting_err end
    local chosen, activation_err, admitted = plugins.compile(composed.plugins, defaults.namespace, configs)
    if activation_err or not chosen or not admitted then return nil, activation_err end
    local field_types, type_err = schema.plugin_types(admitted)
    if type_err or not field_types then return nil, type_err end
    local built, cerr = schema.compile(current, composed, generation, chosen, {
        field_types = field_types, inactive_type = plugins.inactive_type,
        guards = guards.validate, preparers = preparers.validate,
        scope = scopes.validate_adoption,
        predicate = function(compiled: domain.Compiled, where: unknown): error?
            local actor = "00000000-0000-0000-0000-000000000001"
            local resolver = predicates.targets(compiled, nil, {})
            local env, err = operands.prepare(where, board_id, actor, compiled.plugins)
            if err or not env then return err end
            local _, compile_err = predicates.compile(compiled, board_id, actor, where, resolver, { operands = operands.prepare, search = search.predicate }, env)
            return compile_err
        end,
    }, settings :: domain.JsonObject)
    if cerr or not built then return nil, cerr end
    plugin_schema.stamp(built, owners)
    local activations: { domain.PluginDecl } = built.plugins or {}
    for _, plugin in ipairs(activations) do
        local previous_plugin: domain.PluginDecl? = nil
        for _, old in ipairs(current and current.plugins or {}) do if old.use == plugin.use then previous_plugin = old end end
        if previous_plugin then plugin.attachment_id = previous_plugin.attachment_id
        else plugin.attachment_id = attachment_identity.attachment_id(board_id, plugin.use :: string, generation) end
    end
    return { compiled = built, config_changes = config_changes }, nil
end

-- plan_schema compiles and classifies a declaration against the board state at
-- the command head; plan_schema returns it, apply_schema appends it.
local function read_usage(db: storage.Database, board_id: string, targets: domain.UsageTargets): (domain.Usage?, error?)
    local fields, field_err = schema_repo.field_usage(db, board_id)
    if field_err or not fields then return nil, field_err end
    local occupied, item_err = item_index.has_items(db, board_id)
    if item_err then return nil, item_err end
    local usage: domain.Usage = { fields = fields, items = occupied and 1 or 0, types = {}, links = {}, states = {} }
    for _, id in ipairs(targets.item_types) do
        local present, err = item_index.type_used(db, board_id, id)
        if err then return nil, err end
        if present then usage.types[id] = 1 end
    end
    for _, id in ipairs(targets.links) do
        local present, err = link_repo.type_used(db, board_id, id)
        if err then return nil, err end
        if present then usage.links[id] = 1 end
    end
    local states, err = item_index.state_usage(db, board_id, targets.states)
    if err or not states then return nil, err end
    usage.states = states
    return usage, nil
end

function M.plan(db: storage.Database, snapshot: types.SchemaSnapshot, board_id: string, request: domain.SchemaRequest, frozen: types.SchemaPlan?, creating: boolean?): (types.SchemaPlan?, error?)
    local board, previous = snapshot.board, snapshot.declaration
    local generation = board and board.generation or 0
    local pack_base = request.pack and request.pack.base :: { additive: boolean? }?
    if request.pack and not (pack_base and pack_base.additive) then
        local admission_err = M.check_pack_install(db, board_id, board)
        if admission_err then return nil, admission_err end
    end
    local effective: domain.Declaration
    local compiled: domain.Compiled
    local config_changes: { domain.SchemaChange } = {}
    if frozen then
        effective, compiled = declaration.copy(frozen.declaration), declaration.copy(frozen.compiled)
    else
        local proposed, claim_err = plugin_schema.prepare_claims(request.declaration, board and board.compiled)
        if claim_err or not proposed then return nil, claim_err end
        local merged, merr = declaration.merge(previous, proposed)
        if merr or not merged then return nil, merr end
        effective = merged
        local prepared, prepare_err = compile_schema(db, board_id, generation + 1, snapshot, effective, request)
        if prepare_err or not prepared then return nil, prepare_err end
        compiled, config_changes = prepared.compiled, prepared.config_changes
    end
    local binding = creating and "kickside.work.command:stage_binding_preflight" or "kickside.work.command:stage_binding"
    local _, binding_err = funcs.call(binding, { board_id = board_id, compiled = compiled })
    if binding_err then return nil, binding_err :: error end
    local _, limit_err = graph_repo.check(db, board_id, compiled)
    if limit_err then return nil, limit_err end
    declaration.stamp(effective, compiled)
    local digest = schema.digest(compiled)
    if board and board.digest == digest and request.pack == nil and #config_changes == 0 and not next(request.resolutions or {}) then
        return { generation = generation, class = "unchanged", changes = {}, refused = {}, declaration = effective,
            compiled = compiled, digest = digest, unchanged = true, claim = false, migrates = false, maps = table.create(0, 1) }, nil
    end
    local usage: domain.Usage = { fields = {}, items = 0, types = {}, links = {}, states = {} }
    local next_model = schema.model(compiled)
    if board then
        local loaded, uerr = read_usage(db, board_id, changes.usage_targets(board.model, next_model))
        if uerr or not loaded then return nil, uerr end
        usage = loaded
    end
    local removals: { domain.SchemaChange } = {}
    local drops: { types.FieldDrop }? = nil
    if board then
        local findings, patches, keep, review_err = field_removals.review(db, board, next_model, usage, request.resolutions, request.expected_generation)
        if review_err or not findings then return nil, review_err end
        if keep then
            return { generation = generation, class = "unchanged", changes = {}, refused = {}, declaration = previous or effective,
                compiled = board.compiled, digest = board.digest, unchanged = true, claim = false, migrates = false, maps = table.create(0, 1) }, nil
        end
        removals, drops = findings, patches
    elseif next(request.resolutions or {}) then
        return nil, failure.invalid("the initial schema has no field removals", { code = "invalid_field_resolution" })
    end
    local claim: boolean = false
    if not board or board.key_prefix ~= compiled.key_prefix then
        local held, herr = board_repo.prefixes(db, board_id)
        if herr or not held then return nil, herr end
        claim = true
        for _, prefix in ipairs(held) do
            if prefix == compiled.key_prefix then claim = false end
        end
    end
    local maps: domain.StateMaps = table.create(0, 1)
    for _, p in ipairs(request.declaration.processes or {}) do maps[p.id] = p.map or table.create(0, 1) end
    local delta, delta_err = changes.changes(board and board.compiled or nil, compiled, usage, maps)
    if delta_err or not delta then return nil, delta_err end
    local removed_definitions: { [string]: domain.SchemaChange } = {}
    for _, removal in ipairs(removals) do
        if not removal.item_type then removed_definitions[removal.code] = removal
        else delta[#delta + 1] = removal end
    end
    for index, change in ipairs(delta) do
        if change.what == "removed" and removed_definitions[change.code] then delta[index] = removed_definitions[change.code] end
    end
    table.sort(config_changes, function(a, b) return a.code < b.code end)
    for _, change in ipairs(config_changes) do table.insert(delta, change) end
    local refused: { domain.SchemaChange } = {}
    local narrowing: { types.ReferenceNarrowing } = {}
    local other_refusal = false
    for _, c in ipairs(delta) do
        if c.class == "refused" then
            local field = next_model.fields[c.code]
            local before = board and field and board.model.by_id[field.id]
            local target_type = field and field.config.item_type
            if c.what == "config.item_type" and before and before.type == "item" and not before.config.item_type
                and field and field.type == "item" and target_type then
                narrowing[#narrowing + 1] = { field = field, target_type = target_type, change = c }
            else
                other_refusal = true
            end
        end
    end
    local affected = board and layout.unbuilt(board.compiled, compiled) or {}
    if board and not other_refusal and (#affected > 0 or #narrowing > 0) then
        for _, entry in ipairs(narrowing) do entry.change.class = "semantic" end
        local selected: { domain.Field } = {}
        for _, field in ipairs(compiled.fields) do
            for _, code in ipairs(affected) do if field.code == code then selected[#selected + 1] = field end end
        end
        local until_at, deadline_err = limits.deadline("command_deadline_ms")
        if deadline_err or not until_at then return nil, deadline_err end
        local settings, settings_err = limits.read()
        if settings_err or not settings then return nil, settings_err end
        local after = ""
        while true do
            if clock.passed(until_at, time.now()) then return nil, errors.new({ kind = errors.TIMEOUT, message = "schema validation deadline passed", details = { code = "schema_validation_deadline" } }) end
            local ids, err = item_repo.page_live_ids(db, board_id, after, settings.rebuild_batch)
            if err then return nil, err end
            if not ids or #ids == 0 then break end
            local items, ierr = item_repo.many(db, board_id, ids, settings.storage_batch)
            if ierr then return nil, ierr end
            local matches: { [string]: boolean } = {}
            for _, item in ipairs(items or {}) do
                if clock.passed(until_at, time.now()) then return nil, errors.new({ kind = errors.TIMEOUT, message = "schema validation deadline passed", details = { code = "schema_validation_deadline" } }) end
                local _, verr = fields.document(selected, item.document)
                if verr then return nil, verr end
                for index = 1, #narrowing do
                    local entry = narrowing[index]
                    if entry.change.class ~= "refused" then
                        local valid, ref_err = references_match(entry.field, entry.target_type, item, matches, until_at)
                        if ref_err then return nil, ref_err end
                        if not valid then
                            entry.change.class = "refused"
                            entry.change.detail = "a stored reference is unavailable or has a different target type"
                        end
                    end
                end
            end
            after = ids[#ids]
        end
    end
    for _, c in ipairs(delta) do
        if c.class == "refused" then refused[#refused + 1] = c end
    end
    return { generation = generation + 1, class = #refused > 0 and "refused" or changes.classify(board and board.compiled or nil, delta),
        changes = delta :: { domain.SchemaChange },
        refused = refused, declaration = effective, compiled = compiled, digest = digest, unchanged = false, claim = claim,
        maps = maps, drops = drops, migrates = usage.items > 0 and migrating(board, compiled, generation + 1) }, nil
end

local MIGRATION = "add the new field or option, copy the values with apply commands, then remove the old one"
local STATE_MIGRATION = "declare map: { removed_state: new_state } on the process; its items follow at apply"

-- migration_hint names the way out of the refused changes: a state map when only states are removed.
function M.migration_hint(refused: { domain.SchemaChange }): string
    for _, c in ipairs(refused) do
        if c.what == "field.remove" then
            return "review the field removal and choose keep, archive or drop with the current schema generation"
        end
    end
    for _, c in ipairs(refused) do
        if c.what == "config.item_type" and c.detail then
            return "correct the affected field references or make their targets readable, then retry the schema plan"
        end
        if c.what ~= "state.remove" then return MIGRATION end
    end
    return STATE_MIGRATION
end

function M.describe(plan: types.SchemaPlan): domain.SchemaPlanResult
    return { generation = plan.generation, class = plan.class, changes = plan.changes, refused = plan.refused,
        migration = #plan.refused > 0 and M.migration_hint(plan.refused) or nil }
end

return M
