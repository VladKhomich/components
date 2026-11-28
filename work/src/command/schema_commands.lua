-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local schema_repo = require("schema_repo")
local item_index = require("item_index")
local link_repo = require("link_repo")
local job_repo = require("job_repo")
local attachment_identity = require("attachment_identity")
-- Schema commands: plan a declaration against the board, apply it as the next generation (claiming key prefixes
-- on the registry) and wake a parked follow migration. All need ADMIN on the board.
local funcs = require("funcs")
local jobs = require("jobs")
local storage = require("storage")
local consts = require("consts")
local clock = require("clock")
local database = require("database")
local read_threads = require("read_threads")
local threads = require("threads")
local registry = require("registry")
local graph_repo = require("graph_repo")
local schema = require("schema")
local declaration = require("declaration")
local changes = require("changes")
local field_removals = require("field_removals")
local failure = require("failure")
local writer = require("writer")
local receipts = require("receipts")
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

local EV = consts.EVENTS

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

-- current_schema reads the generation and declaration from one planning snapshot.
function M.current_schema(db: storage.Database, board_id: string, expected_generation: integer?): (types.SchemaSnapshot?, error?)
    local board, err = board_repo.get(db, board_id)
    if err then return nil, err end
    local generation = board and board.generation or 0
    if expected_generation ~= nil and expected_generation ~= generation then
        return nil, errors.new({ kind = errors.CONFLICT, message = "schema generation changed", details = { code = "generation_changed", generation = generation } })
    end
    local previous: domain.Declaration? = nil
    if board then
        local row, rerr = schema_repo.generation(db, board_id, generation)
        if rerr then return nil, rerr end
        if not row then return nil, errors.new({ kind = errors.INTERNAL, message = "board has no current declaration", details = { code = "row_corrupt" } }) end
        previous = row.declaration
    end
    return { board = board, declaration = previous }, nil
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
            if clock.passed(deadline) then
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
        if row.active then configs[row.plugin] = row.config end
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
    local chosen, activation_err = plugins.compile(composed.plugins, defaults.namespace, configs)
    if activation_err or not chosen then return nil, activation_err end
    local built, cerr = schema.compile(current, composed, generation, chosen, settings :: domain.JsonObject)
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

local function plan_schema(db: storage.Database, snapshot: types.SchemaSnapshot, board_id: string, request: domain.SchemaRequest, frozen: types.SchemaPlan?, creating: boolean?): (types.SchemaPlan?, error?)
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
        local claim_err = plugin_schema.check_claims(request.declaration, board and board.compiled)
        if claim_err then return nil, claim_err end
        local merged, merr = declaration.merge(previous, request.declaration)
        if merr or not merged then return nil, merr end
        effective = merged
        local prepared, prepare_err = compile_schema(db, board_id, generation + 1, snapshot, effective, request)
        if prepare_err or not prepared then return nil, prepare_err end
        compiled, config_changes = prepared.compiled, prepared.config_changes
    end
    local binding = creating and "kickside.work.service:stage_binding_preflight" or "kickside.work.service:stage_binding"
    local _, binding_err = funcs.call(binding, { board_id = board_id, compiled = compiled })
    if binding_err then return nil, binding_err :: error end
    local _, limit_err = graph_repo.check(db, board_id, compiled)
    if limit_err then return nil, limit_err end
    declaration.stamp(effective, compiled)
    local digest = schema.digest(compiled)
    if board and board.digest == digest and request.pack == nil and #config_changes == 0 and not next(request.resolutions or {}) then
        return { generation = generation, class = "unchanged", changes = {}, refused = {}, declaration = effective,
            compiled = compiled, digest = digest, unchanged = true, claim = false, migrates = false, maps = {} }, nil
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
                compiled = board.compiled, digest = board.digest, unchanged = true, claim = false, migrates = false, maps = {} }, nil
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
    local maps: { [string]: { [string]: string } } = {}
    for _, p in ipairs(request.declaration.processes or {}) do maps[p.id] = p.map or {} end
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
            if clock.passed(until_at) then return nil, errors.new({ kind = errors.TIMEOUT, message = "schema validation deadline passed", details = { code = "schema_validation_deadline" } }) end
            local ids, err = item_repo.page_live_ids(db, board_id, after, settings.rebuild_batch)
            if err then return nil, err end
            if not ids or #ids == 0 then break end
            local items, ierr = item_repo.many(db, board_id, ids, settings.storage_batch)
            if ierr then return nil, ierr end
            local matches: { [string]: boolean } = {}
            for _, item in ipairs(items or {}) do
                if clock.passed(until_at) then return nil, errors.new({ kind = errors.TIMEOUT, message = "schema validation deadline passed", details = { code = "schema_validation_deadline" } }) end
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

local function schema_event(request: domain.SchemaRequest, plan: types.SchemaPlan, claim_version: integer?): domain.Event
    return { type = EV.SCHEMA_APPLIED, subject = "schema", body = { generation = plan.generation,
        pack = request.pack, plugin_configs = request.plugin_configs, declaration = plan.declaration, compiled = plan.compiled,
        digest = plan.digest, class = plan.class, changes = plan.changes, claim_version = claim_version,
        migrates = plan.migrates or nil, maps = plan.maps } }
end

-- Create has authorized the caller but has yet to register the board. Use the
-- ordinary schema compiler and check the registry before giving it an identity.
function M.preflight_create(request: domain.SchemaRequest): error?
    local db, err = database.open()
    if not db then return err end
    local plan, plan_err = plan_schema(db, {}, request.board_id, request, nil, true)
    db:release()
    if plan_err or not plan then return plan_err end
    local size_err = threads.check_event(schema_event(request, plan, nil))
    if size_err then return size_err end
    local client, client_err = read_threads.open()
    if not client then return client_err end
    local _, prefix_err = registry.available_version(client, plan.compiled.key_prefix)
    return prefix_err
end

-- migration_hint names the way out of the refused changes: a state map when only states are removed.
local function migration_hint(refused: { domain.SchemaChange }): string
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

-- plan_schema(request) classifies a declaration without applying it. Needs ADMIN.
function M.prepare_schema(request: domain.SchemaRequest, snapshot: types.SchemaSnapshot?): (types.SchemaPlan?, error?)
    local access_err = writer.require_access(request.board_id, writer.admin_access())
    if access_err then return nil, access_err end
    local db, err = database.open()
    if not db then return nil, err end
    local berr: error?
    if not snapshot then snapshot, berr = M.current_schema(db, request.board_id, request.expected_generation) end
    local plan: types.SchemaPlan?
    local perr: error?
    if not berr and snapshot then plan, perr = plan_schema(db, snapshot, request.board_id, request) end
    db:release()
    if berr or perr or not plan then return nil, berr or perr end
    return plan, nil
end

function M.describe(plan: types.SchemaPlan): domain.SchemaPlanResult
    return { generation = plan.generation, class = plan.class, changes = plan.changes, refused = plan.refused,
        migration = #plan.refused > 0 and migration_hint(plan.refused) or nil }
end

function M.plan_schema(request: domain.SchemaRequest, snapshot: types.SchemaSnapshot?): (domain.SchemaPlanResult?, error?)
    local plan, err = M.prepare_schema(request, snapshot)
    if err or not plan then return nil, err end
    return M.describe(plan), nil
end

-- apply_schema(request) appends the declaration as the next generation, expecting
-- the thread head. Needs ADMIN.
function M.apply_schema(request: domain.SchemaRequest, frozen: types.SchemaPlan?, boundary: domain.Deadline?, reviewed: types.ReviewedSchema?): (domain.SchemaResult?, error?)
    local context, trace_err = receipts.trace(request.trace_context, "work.schema")
    if trace_err then return nil, trace_err end
    request.trace_context = context
    local board_id = request.board_id
    local access_err = writer.require_access(board_id, writer.admin_access())
    if access_err then return nil, access_err end
    local c, cerr = read_threads.open()
    if not c then return nil, cerr end
    local until_at, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not until_at then return nil, deadline_err end
    if boundary and boundary.ns < until_at.ns then until_at = boundary end
    local marker: string? = nil
    local hashed: string? = nil
    if request.key ~= nil then
        if request.key == "" then return nil, failure.invalid("key must not be empty") end
        marker = "schema/" .. request.key
        hashed = receipts.request_hash({ op = "schema", board_id = board_id, pack = request.pack, declaration = request.declaration,
            expected_generation = request.expected_generation, source = request.source or "api", origin = request.origin,
            plugin_configs = request.plugin_configs, resolutions = request.resolutions, reviewed = reviewed and reviewed.fingerprint })
    end
    local function replay(): (domain.SchemaResult?, error?)
        if not marker or not hashed then return nil, nil end
        local found, ferr = receipts.command(board_id, marker)
        if not ferr and not found then
            local _, cerr = receipts.covered(board_id, until_at)
            if cerr then return nil, cerr end
            found, ferr = receipts.command(board_id, marker)
        end
        if ferr or not found then return nil, ferr end
        if found.receipt.request_hash ~= hashed then return nil, receipts.conflict_of() end
        local result = found.receipt.result :: domain.SchemaResult
        result.seq, result.as_of, result.replayed = found.seq, found.seq, true
        return result, nil
    end
    while not clock.passed(until_at) do
        local stored, rerr = replay()
        if rerr or stored then return stored, rerr end
        local last_seq, cu_err = receipts.covered(board_id, until_at)
        if cu_err or not last_seq then return nil, cu_err end
        local db, derr = database.open()
        if not db then return nil, derr end
        local snapshot, berr = M.current_schema(db, board_id, request.expected_generation)
        local board = snapshot and snapshot.board
        local plan: types.SchemaPlan?
        local perr: error?
        local head = 0
        if not berr and snapshot then
            head = math.max(board and board.applied_seq or 0, last_seq)
            if reviewed then
                if head ~= reviewed.head then perr = failure.head_changed("Board head changed. Review the schema change again.")
                else plan, perr = reviewed.plan(db, snapshot) end
            else
                plan, perr = plan_schema(db, snapshot, board_id, request, frozen)
            end
        end
        db:release()
        local stored, rerr = replay()
        if rerr or stored then return stored, rerr end
        if berr then return nil, berr end
        if perr or not plan then return nil, perr end
        if #plan.refused > 0 then
            return nil, failure.invalid("schema change reinterprets stored values", { code = "migration_required",
                changes = plan.refused :: { domain.JsonObject }, migration = migration_hint(plan.refused) })
        end
        if not reviewed then
            local _, binding_err = funcs.call("kickside.work.service:stage_binding", { board_id = board_id, compiled = plan.compiled, install = true })
            if binding_err then return nil, binding_err :: error end
        end
        if plan.unchanged and not marker then
            return { generation = plan.generation, class = "unchanged", changes = {}, as_of = head }, nil
        end
        local result: domain.SchemaResult = { generation = plan.generation, class = plan.class, changes = plan.changes }
        local claim: domain.Write? = nil
        local claim_version: integer? = nil
        if plan.claim then
            local kerr: error?
            claim, kerr = registry.claim(c, plan.compiled.key_prefix, board_id, writer.actor_id(), writer.stamp_now(), request.trace_context)
            if kerr or not claim then return nil, kerr end
            claim_version = (claim.expect_version :: integer) + 1
        end
        local event = schema_event(request, plan, claim_version)
        local actor, at, source = writer.actor_id(), writer.stamp_now(), request.source or "api"
        receipts.decorate(event, actor, at, source, request.origin, request.trace_context)
        if marker and hashed then
            event.body.command_key = marker
            receipts.mark({ event }, marker, { request_hash = hashed, result = result :: domain.JsonObject })
        end
        local events: { domain.Event } = {}
        for _, drop in ipairs(plan.drops or {}) do
            local change: domain.Event = { type = EV.ITEM_CHANGED, subject = "i:" .. drop.item,
                body = { item = drop.item, patch = drop.patch, schema_generation = plan.generation - 1 } }
            receipts.decorate(change, actor, at, source, request.origin, request.trace_context)
            events[#events + 1] = change
        end
        events[#events + 1] = event
        local write: domain.Write = { group = "schema", events = events, ops = {}, expect_head = head, caller_expect = false }
        local writes: { domain.Write } = plan.unchanged and {} or { write }
        if marker and hashed and plan.unchanged then
            local receipt = receipts.claim(board_id, marker, hashed, result :: domain.JsonObject, head)
            receipt.expect_head = head
            receipts.decorate(receipt.events[1], writer.actor_id(), writer.stamp_now(), request.source or "api", request.origin, request.trace_context)
            table.insert(writes, 1, receipt)
        end
        if claim then table.insert(writes, 1, claim) end
        local max_seq, aerr = threads.append(c, board_id, writes)
        if aerr then
            local stored, rerr = replay()
            if rerr or stored then return stored, rerr end
            if reviewed and threads.mismatch(aerr, "head_mismatch") then return nil, failure.head_changed("Board head changed. Review the schema change again.") end
            if plan.claim and threads.mismatch(aerr, "version_mismatch") then return nil, registry.taken(plan.compiled.key_prefix) end
            if not threads.mismatch(aerr, "head_mismatch") and not threads.mismatch(aerr, "version_mismatch") then return nil, errors.wrap(aerr, "board append failed") end
        else
            local as_of, done_err = receipts.covered(board_id, until_at, max_seq)
            if done_err or not as_of then return nil, done_err end
            result.seq = max_seq
            result.as_of = as_of
            return result, nil
        end
    end
    return nil, failure.busy()
end

-- resume_migration(request) wakes the board's parked follow migration so it continues from where it stopped. Needs ADMIN.
function M.resume_migration(request: domain.ResumeMigrationRequest): (domain.ResumeMigrationResult?, error?)
    local board_id = request.board_id
    local access_err = writer.require_access(board_id, writer.admin_access())
    if access_err then return nil, access_err end
    local db, derr = database.open()
    if not db then return nil, derr end
    local parked, perr = job_repo.parked_migration(db, board_id)
    db:release()
    if perr then return nil, perr end
    if not parked then return nil, failure.invalid("board has no parked migration", { code = "no_parked_migration" }) end
    local woken, werr = jobs.wake_job(parked.job_id, { control = true })
    if werr or not woken then return nil, errors.wrap(werr or errors.new({ kind = errors.INTERNAL, retryable = false, message = "operation returned no result", details = { code = "internal" } }), "migration wake failed") end
    return { resumed = woken.woken == true, job_id = parked.job_id }, nil
end

return M
