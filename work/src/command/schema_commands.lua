-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local board_repo = require("board_repo")
local schema_repo = require("schema_repo")
local job_repo = require("job_repo")
local plugin_lifecycle = require("plugin_lifecycle")
local funcs = require("funcs")
local jobs = require("jobs")
local storage = require("storage")
local consts = require("consts")
local clock = require("clock")
local database = require("database")
local read_threads = require("read_threads")
local threads = require("threads")
local registry = require("registry")
local failure = require("failure")
local writer = require("writer")
local receipts = require("receipts")
local domain = require("domain")
local types = require("types")
local limits = require("limits")

local schema_plan = require("schema_plan")
local M = {}

local EV = consts.EVENTS

-- current_schema reads the generation and declaration from one planning snapshot.
function M.current_schema(db: storage.Database, board_id: string, expected_generation: integer?): (types.SchemaSnapshot?, error?)
    local board, err = board_repo.get(db, board_id)
    if err then return nil, err end
    local generation = board and board.generation or 0
    if expected_generation ~= nil and expected_generation ~= generation then
        return nil, failure.generation_changed(generation)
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
    local plan, plan_err = schema_plan.plan(db, {}, request.board_id, request, nil, true)
    db:release()
    if plan_err or not plan then return plan_err end
    local size_err = threads.check_event(schema_event(request, plan, nil))
    if size_err then return size_err end
    local client, client_err = read_threads.open()
    if not client then return client_err end
    local _, prefix_err = registry.available_version(client, plan.compiled.key_prefix)
    return prefix_err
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
    if not berr and snapshot then plan, perr = schema_plan.plan(db, snapshot, request.board_id, request) end
    db:release()
    if berr or perr or not plan then return nil, berr or perr end
    return plan, nil
end

function M.plan_schema(request: domain.SchemaRequest, snapshot: types.SchemaSnapshot?): (domain.SchemaPlanResult?, error?)
    local plan, err = M.prepare_schema(request, snapshot)
    if err or not plan then return nil, err end
    return schema_plan.describe(plan), nil
end

-- apply_schema(request) appends the declaration as the next generation, expecting
-- the thread head. Needs ADMIN.
function M.apply_schema(request: domain.SchemaRequest, frozen: types.SchemaPlan?, boundary: domain.Deadline?, reviewed: types.ReviewedSchema?): (domain.SchemaResult?, error?)
    local board_id = request.board_id
    local access_err = writer.require_access(board_id, writer.admin_access())
    if access_err then return nil, access_err end
    local context, trace_err = receipts.trace(request.trace_context, "work.schema")
    if trace_err then return nil, trace_err end
    request.trace_context = context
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
    local reconcile_err = plugin_lifecycle.reconcile(board_id)
    if reconcile_err then return nil, reconcile_err end
    local function replay(): (domain.SchemaResult?, error?)
        if not marker or not hashed then return nil, nil end
        local found, ferr = receipts.replay(board_id, marker)
        if not ferr and not found then
            local _, cerr = receipts.covered(board_id, until_at)
            if cerr then return nil, cerr end
            found, ferr = receipts.replay(board_id, marker)
        end
        if ferr or not found then return nil, ferr end
        if found.receipt.request_hash ~= hashed then return nil, receipts.conflict_of() end
        local result = found.receipt.result :: domain.SchemaResult
        result.seq, result.as_of, result.replayed = found.seq, found.seq, true
        return result, nil
    end
    while not clock.passed(until_at, time.now()) do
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
                plan, perr = schema_plan.plan(db, snapshot, board_id, request, frozen)
            end
        end
        db:release()
        local stored, rerr = replay()
        if rerr or stored then return stored, rerr end
        if berr then return nil, berr end
        if perr or not plan then return nil, perr end
        if #plan.refused > 0 then
            return nil, failure.invalid("schema change reinterprets stored values", { code = "migration_required",
                changes = plan.refused :: { domain.JsonObject }, migration = schema_plan.migration_hint(plan.refused) })
        end
        if not reviewed then
            local _, binding_err = funcs.call("kickside.work.command:stage_binding", { board_id = board_id, compiled = plan.compiled, install = true })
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
        local max_seq, as_of, aerr = writer.commit(c, board_id, writes, until_at)
        if aerr then
            if max_seq then return nil, aerr end
            local stored, rerr = replay()
            if rerr or stored then return stored, rerr end
            if reviewed and threads.mismatch(aerr, "head_mismatch") then return nil, failure.head_changed("Board head changed. Review the schema change again.") end
            if plan.claim and threads.mismatch(aerr, "version_mismatch") then return nil, registry.taken(plan.compiled.key_prefix) end
            if not threads.mismatch(aerr, "head_mismatch") and not threads.mismatch(aerr, "version_mismatch") then return nil, errors.wrap(aerr, "board append failed") end
        else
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
    local reconcile_err = plugin_lifecycle.reconcile(board_id)
    if reconcile_err then return nil, reconcile_err end
    local woken, werr = jobs.wake_job(parked.job_id, { control = true })
    if werr or not woken then return nil, errors.wrap(werr or errors.new({ kind = errors.INTERNAL, retryable = false, message = "operation returned no result", details = { code = "internal" } }), "migration wake failed") end
    return { resumed = woken.woken == true, job_id = parked.job_id }, nil
end

return M
