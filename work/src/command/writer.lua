-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local security = require("security")
local component = require("component")
local clock = require("clock")
local failure = require("failure")
local error_envelope = require("error_envelope")
local read_threads = require("read_threads")
local threads = require("threads")
local receipts = require("receipts")
local domain = require("domain")
local limits = require("limits")
local guards = require("guards")

local database = require("database")
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local boards = require("boards")
local principals = require("principals")
local identifiers = require("identifiers")
local rules = require("rules")
local consts = require("consts")
local plan_rules = require("plan_rules")
local plugin_lifecycle = require("plugin_lifecycle")
local types = require("types")
local uuid = require("uuid")

local M = {}

-- stamp_now is the command time in canonical UTC precision.
function M.stamp_now(): string
    return clock.timestamp(time.now())
end

-- Commands carry WRITE; read surfaces check READ independently.
function M.write_access(): integer
    return component.ACCESS.WRITE :: integer
end

function M.admin_access(): integer
    return component.ACCESS.ADMIN :: integer
end

local function missing_actor(): error
    return errors.new({ details = { code = "authentication_required" }, kind = errors.PERMISSION_DENIED, message = "an authenticated actor is required" })
end

function M.require_access(board_id: string, access: integer): error?
    if not security.actor() then return missing_actor() end
    if board_id == "" then return failure.invalid("board_id required") end
    local _, err = component.validate_access(board_id, access)
    if err then
        local received = err :: error
        local details = received:details() or {}
        if received:kind() == errors.PERMISSION_DENIED and details.code == nil then
            return error_envelope.wrap(received, "board access denied", { code = "board_access_denied", board_id = board_id, access = access })
        end
        return errors.wrap(received, "board access denied")
    end
    return nil
end

-- actor_id names the caller; require_access has already refused calls without one.
function M.actor_id(): string
    return (security.actor() :: security.Actor):id()
end

function M.owner_access(board_id: string, actor_id: string): error?
    if M.actor_id() == actor_id then return nil end
    return M.require_access(board_id, M.admin_access())
end

function M.invariants(board: domain.Board, item: domain.Item, ids: { string }): { domain.Finding }
    local allowed, findings, err = guards.evaluate(board, item, nil, ids)
    if err then return { { code = "guard_unavailable", message = err:message() } } end
    return not allowed and findings or {}
end

local function stamp(write: domain.Write, ctx: types.ApplyContext, audit: string?)
    local command = ctx.command
    for _, event in ipairs(write.events) do
        receipts.decorate(event, ctx.actor, ctx.at, command.source, command.origin, command.trace_context)
        event.body.audit = audit
    end
end

-- status_of maps an append failure onto the outcome status that names it.
local function status_of(err: error): string
    local kind = err:kind()
    if kind == errors.PERMISSION_DENIED then return "denied" end
    if kind == errors.INVALID then return "invalid" end
    return "unavailable"
end

-- fill_keys sets the item key on every outcome that names an item, from the
-- projection the command waited for.
local function fill_keys(board_id: string, outcomes: { domain.Outcome }, replayed: boolean?): error?
    local ids: { string } = {}
    local seen: { [string]: boolean } = {}
    for _, o in ipairs(outcomes) do
        if o.item and not seen[o.item] then
            seen[o.item] = true
            ids[#ids + 1] = o.item
        end
    end
    if #ids == 0 then return nil end
    local settings, settings_err = limits.read()
    if settings_err or not settings then return settings_err end
    local board: domain.Board?
    local rows, err = database.with_db(function(db)
        local read, read_err = board_repo.get(db, board_id)
        if not read then return nil, read_err end
        board = read
        return item_repo.many(db, board_id, ids, settings.storage_batch)
    end)
    if not board or not rows then return err end
    local principal_err = principals.resolve(board)
    if principal_err then return principal_err end
    local keys: { [string]: string } = {}
    for _, it in ipairs(rows) do
        if it.life ~= "purged" and rules.visible(board, it.document) then keys[it.item_id] = identifiers.key_of(board.key_prefix, it.number) end
    end
    for _, o in ipairs(outcomes) do
        if o.item then
            if keys[o.item] then o.key = keys[o.item]
            else
                o.item, o.version, o.key, o.comment = nil, nil, nil, nil
                if replayed then
                    o.status = "invalid"
                    o.findings = { { code = "unknown_item", message = "item is unavailable" } }
                end
            end
        end
    end
    return nil
end

local function mismatch_subject(err: error): string?
    if not threads.mismatch(err, "version_mismatch") then return nil end
    local subject = (err:details() or {}).subject
    return type(subject) == "string" and subject or nil
end

-- roll_back marks an outcome as not applied because the command did not land.
local function roll_back(outcome: domain.Outcome)
    outcome.status = "unchanged"
    outcome.rolled_back = true
end

local function conflict_outcomes(outcomes: { domain.Outcome }, write: domain.Write, selected: { domain.Outcome })
    for _, i in ipairs(write.ops) do
        local o = selected[i]
        o.status = "conflict"
        o.version, o.rolled_back = nil, nil
        local subject = o.comment and "comment" or "item"
        o.findings = { { code = "version_mismatch", message = subject .. " changed since the command read it" } }
        outcomes[i] = o
    end
end

local function finish(ctx: types.ApplyContext, outcomes: { domain.Outcome }, applied: boolean, seq: integer?, replayed: boolean?): (domain.ApplyResult?, error?)
    local as_of = replayed and seq or nil
    if not as_of then
        local cu_err: error?
        as_of, cu_err = receipts.covered(ctx.board_id, ctx.until_at, seq)
        if cu_err or not as_of then return nil, cu_err end
    end
    local kerr = fill_keys(ctx.board_id, outcomes, replayed)
    if kerr then return nil, kerr end
    return { outcomes = outcomes, applied = applied, seq = seq, as_of = as_of, replayed = replayed }, nil
end

-- groups_of partitions op indices by the write group they join, in order of first appearance.
local function groups_of(keys: { string }, indices: { integer }): ({ string }, { [string]: { integer } })
    local groups: { [string]: { integer } } = {}
    local order: { string } = {}
    for _, i in ipairs(indices) do
        local g = keys[i]
        if not groups[g] then
            groups[g] = {}
            order[#order + 1] = g
        end
        table.insert(groups[g], i)
    end
    return order, groups
end

local function run_atomic(ctx: types.ApplyContext, plan: (types.PlanContext) -> (types.WritePlan?, error?)): (domain.ApplyResult?, error?)
    local expected_head = ctx.command.expected_head
    for _ = 1, consts.LIMITS.prepare_retries + 1 do
        if clock.passed(ctx.until_at, time.now()) then break end
        local hit, ferr = receipts.atomic_apply(ctx)
        if ferr then return nil, ferr end
        if hit then return finish(ctx, receipts.apply_outcomes(hit), true, hit.seq, true) end
        if ctx.command.replay_only then
            return nil, errors.new({ kind = errors.CONFLICT, message = "the command has no retained receipt",
                details = { code = "replay_unavailable" } })
        end
        local last_seq, cu_err = receipts.covered(ctx.board_id, ctx.until_at)
        if cu_err or not last_seq then return nil, cu_err end
        if expected_head ~= nil and last_seq ~= expected_head then
            local replay, replay_err = receipts.atomic_apply(ctx)
            if replay_err then return nil, replay_err end
            if replay then return finish(ctx, receipts.apply_outcomes(replay), true, replay.seq, true) end
            return nil, failure.head_changed()
        end
        local selected, plan_err = plan({ board_id = ctx.board_id, deadline = ctx.until_at, head = last_seq, keyed = ctx.base ~= nil, actor = ctx.actor, at = ctx.at })
        if plan_err or not selected then return nil, plan_err end
        local outcomes = selected.outcomes
        local hit, recovery_err = receipts.atomic_apply(ctx)
        if recovery_err then return nil, recovery_err end
        if hit then return finish(ctx, receipts.apply_outcomes(hit), true, hit.seq, true) end
        if expected_head ~= nil and selected.as_of > expected_head then return nil, failure.head_changed() end
        if clock.passed(ctx.until_at, time.now()) then return nil, failure.busy() end
        local writes: { domain.Write } = selected.writes
        if selected.refused then
            for _, outcome in ipairs(outcomes) do
                if outcome.status == "applied" or outcome.status == "unchanged" then roll_back(outcome) end
            end
            return finish(ctx, outcomes, false, nil, nil)
        end
        if #writes == 0 then return finish(ctx, outcomes, false, nil, nil) end
        for _, write in ipairs(writes) do
            local w = write :: domain.Write
            -- The covered cursor includes sibling outputs the item projection skips.
            if not w.thread_id or w.thread_id == ctx.board_id then
                -- A provider's admission describes this prepared board snapshot.
                local head = selected.fence_head and selected.as_of or w.expect_head
                w.expect_head = expected_head or (head and math.max(head, last_seq))
            end
            stamp(w, ctx, selected.audit)
        end
        receipts.seal_atomic(ctx, writes, outcomes)
        local max_seq, aerr = threads.append(ctx.c, ctx.board_id, writes)
        if not aerr then return finish(ctx, outcomes, true, max_seq, nil) end
        local hit, ferr = receipts.atomic_apply(ctx)
        if ferr then return nil, ferr end
        if hit then return finish(ctx, receipts.apply_outcomes(hit), true, hit.seq, true) end
        local subject = mismatch_subject(aerr)
        local stale_head = threads.mismatch(aerr, "head_mismatch")
        if stale_head and expected_head ~= nil then return nil, failure.head_changed() end
        if not subject and not stale_head then return nil, errors.wrap(aerr, "board append failed") end
        for _, w in ipairs(writes) do
            if w.expect_subject == subject and w.caller_expect then
                for _, outcome in ipairs(outcomes) do roll_back(outcome) end
                conflict_outcomes(outcomes, w, selected.outcomes)
                return finish(ctx, outcomes, false, nil, nil)
            end
        end
    end
    return nil, failure.busy()
end

local function run_independent(ctx: types.ApplyContext, plan: (types.PlanContext) -> (types.WritePlan?, error?), keys: { string }): (domain.ApplyResult?, error?)
    local pending: { integer } = {}
    for i = 1, #keys do pending[i] = i end
    local outcomes: { domain.Outcome } = {}
    local last_append: integer? = nil
    local replayed = false
    local wrote = false
    local function recover(): error?
        local order, groups = groups_of(keys, pending)
        local found, err = receipts.group_receipts(ctx, order)
        if err or not found then return err end
        local remaining: { integer } = {}
        for _, group in ipairs(order) do
            local hit = found[group]
            if hit then
                for _, outcome in ipairs(receipts.apply_outcomes(hit)) do outcomes[outcome.op] = outcome end
                if not last_append or hit.seq > last_append then last_append = hit.seq end
                replayed = true
            else
                for _, i in ipairs(groups[group]) do remaining[#remaining + 1] = i end
            end
        end
        table.sort(remaining)
        pending = remaining
        return nil
    end
    for _ = 1, consts.LIMITS.prepare_retries + 1 do
        if #pending == 0 or clock.passed(ctx.until_at, time.now()) then break end
        local recovery_err = recover()
        if recovery_err then return nil, recovery_err end
        if #pending == 0 then break end
        local last_seq, cu_err = receipts.covered(ctx.board_id, ctx.until_at)
        if cu_err or not last_seq then return nil, cu_err end
        local selected, plan_err = plan({ board_id = ctx.board_id, deadline = ctx.until_at, head = last_seq, keyed = ctx.base ~= nil, actor = ctx.actor, at = ctx.at, indices = pending })
        if plan_err or not selected then return nil, plan_err end
        local recovery_err = recover()
        if recovery_err then return nil, recovery_err end
        if #pending == 0 then break end
        local remaining: { [integer]: boolean } = {}
        for _, i in ipairs(pending) do remaining[i] = true end
        local writes: { domain.Write } = {}
        local in_write: { [integer]: boolean } = {}
        for _, w in ipairs(selected.writes) do
            if #w.ops == 0 or remaining[w.ops[1]] then
                writes[#writes + 1] = w
                for _, i in ipairs(w.ops) do in_write[i] = true end
            end
        end
        local retry: { integer } = {}
        for _, i in ipairs(pending) do
            if not in_write[i] then outcomes[i] = selected.outcomes[i] end
        end
        for _, w in ipairs(writes) do
            local w_outcomes: { domain.Outcome } = {}
            for _, i in ipairs(w.ops) do w_outcomes[#w_outcomes + 1] = selected.outcomes[i] end
            stamp(w, ctx, selected.audit)
            local batch, claimed = receipts.seal_group(ctx, w, w_outcomes, w.group == plan_rules.FREE)
            local max_seq, aerr = threads.append(ctx.c, ctx.board_id, batch)
            local committed = not aerr
            if claimed and not aerr then ctx.claim_version = (ctx.claim_version :: integer) + 1 end
            if aerr and ctx.base then
                local order = groups_of(keys, w.ops)
                local found, ferr = receipts.group_receipts(ctx, order)
                if ferr then return nil, ferr end
                if found and found[w.group] then
                    local hit = found[w.group]
                    w_outcomes = receipts.apply_outcomes(hit)
                    max_seq, aerr = hit.seq, nil
                end
            end
            if not aerr then
                if ctx.base then ctx.claimed = true end
                for _, o in ipairs(w_outcomes) do outcomes[o.op] = o end
                if committed then wrote = true else replayed = true end
                if not last_append or (max_seq :: integer) > last_append then last_append = max_seq end
            elseif threads.mismatch(aerr, "head_mismatch") or (mismatch_subject(aerr) and (not w.caller_expect or mismatch_subject(aerr) ~= w.expect_subject)) then
                for _, i in ipairs(w.ops) do retry[#retry + 1] = i end
            elseif mismatch_subject(aerr) then
                conflict_outcomes(outcomes, w, selected.outcomes)
            else
                local status = status_of(aerr)
                local details = aerr:details()
                local code = details and details.code == "event_too_large" and "event_too_large" or status
                for _, i in ipairs(w.ops) do
                    outcomes[i] = { op = i, status = status, error = { kind = aerr:kind(), message = aerr:message(), retryable = aerr:retryable(), details = details }, findings = { { code = code, message = aerr:message() } } }
                end
            end
        end
        table.sort(retry)
        pending = retry
    end
    if #pending > 0 and not next(outcomes) and clock.passed(ctx.until_at, time.now()) then return nil, failure.busy() end
    for _, i in ipairs(pending) do
        outcomes[i] = { op = i, status = "conflict", findings = { { code = "busy", message = "item kept changing while the command ran" } } }
    end
    return finish(ctx, outcomes, wrote or replayed, last_append, (replayed and not wrote) and true or nil)
end

function M.run(command: types.Command, plan: (types.PlanContext) -> (types.WritePlan?, error?)): (domain.ApplyResult?, error?)
    local actor = security.actor()
    if not actor then return nil, missing_actor() end
    local board_id, resolve_err = command.board_id, nil :: error?
    if not board_id then board_id, resolve_err = boards.resolve(nil) end
    if not board_id then return nil, resolve_err end
    local access_err = M.require_access(board_id, command.access)
    if access_err then return nil, access_err end
    if command.trace_kind then
        local trace, trace_err = receipts.trace(command.trace_context, command.trace_kind)
        if trace_err then return nil, trace_err end
        command.trace_context = trace
    end
    local until_at, deadline_err = limits.deadline("command_deadline_ms")
    if not until_at then return nil, deadline_err end
    if command.deadline and command.deadline.ns < until_at.ns then until_at = command.deadline end
    if clock.passed(until_at, time.now()) then return nil, failure.busy() end
    if not command.replay_only then
        local reconcile_err = plugin_lifecycle.reconcile(board_id)
        if reconcile_err then return nil, reconcile_err end
    end
    local boundary: integer?
    local boundary_err: error?
    if command.key then
        boundary, boundary_err = read_threads.prune_boundary(board_id)
        if boundary == nil then return nil, boundary_err end
    end
    local c, open_err = read_threads.open()
    if not c then return nil, open_err end
    local ctx: types.ApplyContext = {
        command = command, c = c, board_id = board_id, actor = actor:id(), at = M.stamp_now(),
        base = command.key and (command.namespace or "apply") .. "/" .. command.key or nil,
        until_at = until_at, prune_boundary = boundary, generation = uuid.v4(),
    }
    if command.groups then return run_independent(ctx, plan, command.groups) end
    return run_atomic(ctx, plan)
end

function M.commit(client: domain.ThreadClient, board_id: string, writes: { domain.Write }, deadline: domain.Deadline): (integer?, integer?, error?)
    local seq, err = threads.append(client, board_id, writes)
    if err then return nil, nil, err end
    local as_of, cover_err = receipts.covered(board_id, deadline, seq)
    return seq, as_of, cover_err
end

-- A keyed phase carries a receipt. Snapshot checks fence their own head.
function M.system(board_id: string, key: string?, writes: { domain.Write }, result: domain.JsonObject, boundary: domain.Deadline?): (domain.JsonObject?, error?)
    local until_at, deadline_err = limits.deadline("command_deadline_ms")
    if deadline_err or not until_at then return nil, deadline_err end
    if boundary and boundary.ns < until_at.ns then until_at = boundary end
    if key then
        local head, cerr = receipts.covered(board_id, until_at)
        if cerr then return nil, cerr end
        local hit, herr = receipts.replay(board_id, key)
        if herr then return nil, herr end
        if hit then return hit.receipt.result, nil end
        local claim = receipts.claim(board_id, key, receipts.request_hash(result), result, head :: integer)
        table.insert(writes, 1, claim)
    end
    for _, write in ipairs(writes) do
        for _, event in ipairs(write.events) do
            receipts.decorate(event, M.actor_id(), M.stamp_now(), event.body.source or "work", nil, event.trace_context)
        end
    end
    local c, err = read_threads.open()
    if err or not c then return nil, err end
    local seq, _, aerr = M.commit(c, board_id, writes, until_at)
    if aerr then
        if seq or not key then return nil, aerr end
        local _, uerr = receipts.covered(board_id, until_at)
        if uerr then return nil, uerr end
        local replayed, rerr = receipts.replay(board_id, key)
        if rerr then return nil, rerr end
        if replayed then return replayed.receipt.result, nil end
        return nil, aerr
    end
    return result, nil
end

function M.progress(board_id: string, id: string, kind: string, processed: integer, total: integer, status: string, counts: { [string]: integer }, boundary: domain.Deadline?): error?
    local event: domain.Event = { type = "kickside.work.events:" .. kind .. ".progress", subject = kind .. ":" .. id,
        body = { operation_id = id, processed = processed, total = total, status = status, counts = counts } }
    local _, err = M.system(board_id, kind .. "/" .. id .. "/" .. status .. "/" .. processed,
        { { group = kind, events = { event }, ops = {}, caller_expect = false } }, {}, boundary)
    return err
end

return M
