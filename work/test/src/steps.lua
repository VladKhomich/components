-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Typed shortcuts for harness tests: one-op commands and item reads.
local json = require("json")
local time = require("time")
local sql = require("sql")
local channel = require("channel")
local process = require("process")
local funcs = require("funcs")
local fixture = require("fixture")
local actors = require("actors")
local retention = require("retention")
local policy = require("policy")
local defaults = require("defaults")
local retention_rules = require("retention_rules")
local domain = require("domain")
local clock = require("clock")
local component = require("component")
local jobs = require("jobs")

local M = {}

type Map = { [string]: unknown }
type PluginView = domain.PluginView
M.Map = Map
M.PluginView = PluginView

-- detail renders an error with its details for assertion messages.
function M.detail(err: unknown): string
    if err == nil then return "no error" end
    return tostring(err) .. " " .. json.encode((err :: error):details() or {})
end

function M.call(h: fixture.Handle, method: string, input: unknown): Map
    local out, err = h.call(method, input)
    assert(not err and out, M.detail(err))
    return out :: Map
end

function M.purge(h: fixture.Handle, id: string)
    local now = time.now():add(15 * 24 * time.HOUR)
    local seq = 0
    M.retention_sweep(function(): boolean
        for _, event in ipairs(M.events(h)) do
            if event.type == "kickside.work.events:item.purged" and event.body.item == id then
                seq = event.seq :: integer
                return true
            end
        end
        return false
    end, function() return M.retention_run(now) end)
    M.wait_for_meta(h.id, "the purge to reach the board projection", function(): boolean
        return (M.call(h, "get_schema", {}).as_of :: integer) >= seq
    end)
end

function M.archive_fields(h: fixture.Handle, declaration: unknown): Map
    local plan = M.call(h, "plan_schema", { declaration = declaration })
    local choices: { [string]: string } = {}
    assert(plan.class == "refused" and #plan.refused > 0, "expected live field removals")
    for _, finding in ipairs(plan.refused) do
        assert(finding.what == "field.remove", "expected a field removal")
        choices[finding.path] = "archive"
    end
    return M.call(h, "apply_schema", { declaration = declaration, expected_generation = (plan.generation :: integer) - 1, resolutions = choices })
end

function M.retention_run(now: time.Time?): Map
    local out, err = funcs.call("app:retention_at", { at = clock.timestamp(now or time.now()) })
    assert(not err, M.detail(err))
    local result = out :: Map
    assert(result.success == true, M.detail(result.error))
    return result
end

function M.policy_defaults(): domain.JsonObject
    return assert(defaults.read()) :: domain.JsonObject
end

function M.retention_visit(db: sql.DB, board_id: string, now: domain.Deadline?): domain.RetentionVisit
    local board = assert(retention.boards(db, { board_after = board_id, board_through = board_id,
        inclusive = 1, board_scan = "all", discovery_turn = 0, pending_page_budget = 0 }, 1))[1]
    local compiled = assert(json.decode(board.compiled :: string)) :: { policy_overrides: domain.JsonObject? }
    local effective = assert(policy.effective(M.policy_defaults(), compiled.policy_overrides))
    local boundary, boundary_err = funcs.call("app:work_call", { op = "contract_request", board_id = board_id,
        request = { contract = "kickside.core:threads", method = "prune_boundary", value = { thread_id = board_id } } })
    assert(not boundary_err and boundary, M.detail(boundary_err))
    local retention_after = type(board.retention_after) == "string" and board.retention_after :: string or nil
    return assert(retention_rules.prepare(board_id, board.tombstone_floor_seq :: integer,
        boundary.max_pruned_seq :: integer, retention_after, effective, now or clock.deadline(0, time.now()), {}))
end

function M.retention_prune(board_id: string, limit: integer, cursor: string?, at: domain.Deadline?)
    local db = assert(sql.get("app:db"))
    local visit = M.retention_visit(db, board_id, at)
    local tx = assert(db:begin())
    local pruned, err = retention.prune_page(tx, db:type(), board_id, limit, cursor, visit.cutoffs, visit.boundary)
    if err then tx:rollback() else assert(tx:commit()) end
    db:release()
    assert(not err, M.detail(err))
    return assert(pruned)
end

function M.count_rows(name: string, board_id: string, suffix: string?): integer
    local db = assert(sql.get("app:db"))
    local rows = assert(db:query("SELECT COUNT(*) AS n FROM " .. name .. " WHERE board_id = $1" .. (suffix or ""), { board_id }))
    db:release()
    return tonumber(rows[1].n) :: integer
end

-- A fixture behind the cursor becomes visible in the next complete sweep.
function M.retention_sweep(check: (() -> boolean)?, invoke: (() -> Map)?): (integer, Map)
    local runs, completed = 0, 0
    local call = invoke or M.retention_run
    while true do
        local result = call()
        runs = runs + 1
        if check and check() then return runs, result end
        if result.needs_continue ~= true then
            if not check then return runs, result end
            completed = completed + 1
            assert(completed < 2, "retention does not reach the declared result after a complete sweep")
        end
    end
end

function M.collect_tombstone(h: fixture.Handle, cursor: unknown): Map
    local retired = M.create(h, "task")
    assert(M.one(h, { op = "delete", item = retired }).status == "applied")
    local stale: Map = {}
    M.retention_sweep(function(): boolean
        stale = M.call(h, "list_changes", { cursor = cursor })
        return stale.gap ~= nil
    end)
    for _, event in ipairs(M.events(h)) do
        if event.type == "kickside.work.events:item.purged" and event.body.item == retired then
            assert(event.seq == stale.gap.floor, "the committed tombstone advances the feed floor")
            return stale
        end
    end
    error("missing committed purge " .. retired)
end

function M.wait_for(what: string, check: () -> boolean, until_at: time.Time?)
    local meta = "work.fixture.realtime"
    local updates = assert(process.listen(meta))
    assert(process.registry.register(meta))
    local deadline = time.after(until_at and until_at:sub(time.now()) or 60 * time.SECOND)
    local ready = check()
    while not ready do
        local selected = channel.select({ updates:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        ready = check()
    end
    assert(process.registry.unregister(meta))
    process.unlisten(updates)
    assert(ready, "timed out waiting for " .. what)
end

function M.wait_for_meta(id: string, what: string, check: () -> boolean, budget: string?)
    local name = "work.fixture.realtime.component." .. id
    local inbox = assert(process.listen(name))
    assert(process.registry.register(name))
    local deadline = time.after(budget or "60s")
    local timed_out = false
    while not check() do
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then
            timed_out = true
            break
        end
    end
    assert(process.registry.unregister(name))
    process.unlisten(inbox)
    if timed_out then error("timed out waiting for " .. what, 0) end
end

function M.wait_for_job(id: string, settled: (Map) -> boolean, budget: string?): integer
    local until_at = budget and assert(time.after(budget)) or assert(time.after("60s"))
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local reads = 0
    local job, err
    repeat
        job, err = jobs.get_job(id)
        reads = reads + 1
        if err then break end
        if job and settled(job :: Map) then
            ticker:stop()
            return reads
        end
    until channel.select({ ticks:case_receive(), until_at:case_receive() }).channel == until_at
    ticker:stop()
    assert(not err, M.detail(err))
    error("job " .. id .. " did not settle: " .. json.encode(job), 0)
end

function M.wait_for_slot(id: string)
    M.wait_for_job(id, function(job): boolean
        return job.status == "done" or job.status == "dead" or job.status == "cancelled"
            or (job.status == "pending" and job.scheduled_at == nil)
    end)
end

function M.pack_done(id: string)
    M.wait_for_slot(id)
    local job = assert(jobs.get_job(id))
    assert(job.status == "pending" and job.last_error == nil, json.encode(job))
end

function M.board_job(board_id: string, job_type: string): string
    local found = assert(jobs.list_owner_jobs({ kind = "component", id = board_id }, { job_type = job_type }, 1))
    return assert(found[1], "missing " .. job_type .. " job for " .. board_id).id
end

function M.plugins_settled(h: fixture.Handle)
    M.wait_for_slot(M.board_job(h.id, "kickside.work.jobs:plugins"))
end

function M.wait_for_rollup(h: fixture.Handle, item: string, field: string, expected: number)
    M.wait_for_meta(h.id, field .. " rollup", function(): boolean
        return (assert(M.get(h, item)).item :: Map).values[field] == expected
    end)
end

function M.migrated(h: fixture.Handle)
    M.wait_for_job(M.board_job(h.id, "kickside.work.jobs:migrate"), function(current): boolean
        return current.status == "pending" and current.scheduled_at == nil and current.last_error == nil
    end)
end

function M.process_jobs(h: fixture.Handle, accepted: { [string]: boolean }): { Map }
    local enrolled = assert(jobs.get_job(M.board_job(h.id, "kickside.work.jobs:process")))
    local found, err = jobs.list_owner_jobs({ kind = "component", id = h.id }, { job_type = enrolled.job_type })
    assert(found, M.detail(err))
    local matching: { Map } = {}
    for _, job in ipairs(found) do
        if accepted[job.status] then matching[#matching + 1] = job end
    end
    return matching
end

local function component_exists(id: string): boolean
    return #assert(component.list_system({ component_ids = { id }, limit = 1 })) ~= 0
end

-- deleted waits until the component deletion job has removed the component.
function M.deleted(id: string, what: string?, job_id: string?)
    if not component_exists(id) then return end
    if not job_id then
        local found = assert(jobs.list_owner_jobs({ kind = "component", id = id },
            { job_type = "kickside.component:delete_worker" }, 1))
        if not found[1] and not component_exists(id) then return end
        job_id = assert(found[1], "component deletion was not queued: " .. id).id :: string
    end
    M.wait_for_job(job_id, function(job): boolean
        return job.status == "done" or job.status == "dead" or job.status == "cancelled"
    end)
    assert(not component_exists(id), what or "component deletion job left the component present")
end

function M.delete_with_attachment(board: fixture.Handle, attachment: string)
    local owned = assert(component.list_system({
        component_ids = { attachment }, meta = { owner = board.id }, limit = 1,
    }))[1]
    assert(owned and owned.deleting_at == nil, "expected a live attachment under board custody: " .. attachment)
    local deletion = M.call(board, "delete", {})
    M.deleted(board.id, nil, deletion.job_id :: string?)
    local event_type = "kickside.lifecycle.events:component.deleted"
    local result = M.call(board, "contract_request", {
        contract = "kickside.core:threads",
        method = "find_event_by_external",
        value = {
            thread_id = assert(component.singleton_component_id("system", "lifecycle")),
            event_type = event_type,
            external_source = "lifecycle",
            external_id = event_type .. ":" .. board.id,
            external_version = "1",
        },
    })
    local event = assert(result.event, "board deletion did not publish a Core lifecycle report") :: Map
    local body = event.body
    if type(body) == "string" then body = assert(json.decode(body)) end
    assert((body :: Map).subject_id == board.id, "Core lifecycle report must identify the board that owns the attachment")
end

-- apply runs one command and returns its result.
function M.apply(h: fixture.Handle, ops: { Map }, extra: Map?): (Map?, error?)
    local request: Map = { ops = ops }
    for k, v in pairs(extra or {}) do request[k] = v end
    local out, err = h.call("apply", request)
    return out :: Map?, err
end

-- apply_batches commits setup operations in bounded commands.
function M.apply_batches(h: fixture.Handle, ops: { Map }): { Map }
    local outcomes: { Map } = {}
    local batch_size = 64
    for first = 1, #ops, batch_size do
        local batch: { Map } = {}
        for i = first, math.min(first + batch_size - 1, #ops) do batch[#batch + 1] = ops[i] end
        local result, err = M.apply(h, batch)
        assert(result, M.detail(err))
        local applied = result.outcomes :: { Map }
        assert(#applied == #batch, "setup command returned the wrong number of outcomes")
        for _, outcome in ipairs(applied) do
            assert(outcome.status == "applied", json.encode(outcome))
            outcomes[#outcomes + 1] = outcome
        end
    end
    return outcomes
end

-- one applies a single op and returns its outcome, failing the test on a command error.
function M.one(h: fixture.Handle, op: Map): Map
    local out, err = M.apply(h, { op })
    assert(not err and out, M.detail(err))
    local outcomes = out.outcomes :: { Map }
    return outcomes[1] :: Map
end

-- create makes one item and returns its id.
function M.create(h: fixture.Handle, type_id: string, values: Map?, parent: string?): string
    local o = M.one(h, { op = "create", type = type_id, values = values or {}, parent = parent })
    assert(o.status == "applied", json.encode(o))
    return o.item :: string
end

-- get reads an item by id, with the given includes.
function M.get(h: fixture.Handle, id: string, include: { string }?): (Map?, error?)
    local out, err = h.call("get", { item = { id = id }, include = include })
    return out :: Map?, err
end

-- item reads an item by id, failing the test on a read error.
function M.item(h: fixture.Handle, id: string): Map
    return assert(M.get(h, id)).item :: Map
end

-- values reads the field values of an item by id.
function M.values(h: fixture.Handle, id: string): Map
    return M.item(h, id).values :: Map
end

-- transition applies a named transition to an item and returns its applied outcome.
function M.transition(h: fixture.Handle, id: string, transition: string): Map
    local o = M.one(h, { op = "transition", item = id, transition = transition })
    assert(o.status == "applied", json.encode(o))
    return o
end

-- held_settings returns hold, which records the board a test changes Work settings on, and reset,
-- which unsets the given keys on that board; reset suits test.after_each.
function M.held_settings(keys: { string }): ((fixture.Handle) -> (), () -> ())
    local held: fixture.Handle? = nil
    local function hold(h: fixture.Handle) held = h end
    local function reset()
        if held then
            for _, key in ipairs(keys) do
                assert(held.call("unset_setting", { namespace = "kickside.work", key = key }))
            end
            held = nil
        end
    end
    return hold, reset
end

-- version is the item's current version.
function M.version(h: fixture.Handle, id: string): integer
    local out, err = M.get(h, id)
    assert(not err and out, M.detail(err))
    return (out.item :: Map).version :: integer
end

-- events lists the board's events with decoded bodies, oldest first.
function M.events(h: fixture.Handle, from_seq: integer?): { Map }
    local page = assert(h.call("events", { from_seq = from_seq }))
    local out: { Map } = {}
    for i, e in ipairs(page.events) do
        local body = e.body
        if type(body) == "string" then body = json.decode(body) end
        out[i] = { id = e.id, trace_context = e.trace_context, seq = e.seq, type = e.type, body = body }
    end
    return out
end

function M.recompute_facts(h: fixture.Handle, expected: integer): { Map }
    local ranges: { Map } = {}
    M.wait_for_meta(h.id, "recompute ranges", function(): boolean
        ranges = {}
        for _, event in ipairs(M.events(h)) do
            if event.type == "kickside.work.events:rollups.recomputed" then ranges[#ranges + 1] = event end
        end
        return #ranges >= expected
    end)
    return ranges
end

-- parallel runs the apply requests at once and returns their results in order.
function M.parallel(h: fixture.Handle, requests: { Map }): { Map }
    local pending = {}
    for i, request in ipairs(requests) do
        local cmd, err = h.executor:async("app:work_call", { op = "apply", board_id = h.id, request = request })
        assert(not err, tostring(err))
        pending[i] = cmd
    end
    local out: { Map } = {}
    for i, cmd in ipairs(pending) do
        local deadline = time.after("120s")
        local selected = channel.select({ cmd:response():case_receive(), deadline:case_receive() })
        assert(selected.channel ~= deadline, "writer timed out")
        local payload, err = cmd:result()
        assert(not err, M.detail(err))
        local result, derr = payload:data()
        assert(not derr, tostring(derr))
        out[i] = result
    end
    return out
end

return M
