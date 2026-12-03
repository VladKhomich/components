-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Typed shortcuts for harness tests: one-op commands and item reads.
local json = require("json")
local time = require("time")
local channel = require("channel")
local process = require("process")
local registry = require("registry")
local jobs = require("jobs")
local domain = require("domain")
local fixture = require("fixture")

local M = {}

type Map = { [string]: unknown }
type PluginView = domain.PluginView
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

local function allow_notices(resources: { string })
    local policy = assert(registry.get("app:realtime_notices"))
    policy.data.policy.resources = resources
    local changes = assert(registry.snapshot()):changes()
    changes:update(policy)
    assert(changes:apply())
end

function M.wait_for_change(id: string, what: string, start: (() -> ())?, check: () -> boolean, until_at: time.Time?)
    local topic = "work.time.fixture.realtime.component." .. id
    local inbox = assert(process.listen(topic))
    assert(process.registry.register(topic))
    allow_notices({ assert(process.pid()) })
    local deadline = time.after(until_at and math.max(1, until_at:sub(time.now()):nanoseconds()) or 60 * time.SECOND)
    if start then start() end
    local ready = check()
    while not ready do
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        ready = check()
    end
    assert(process.registry.unregister(topic))
    process.unlisten(inbox)
    allow_notices({ "app:realtime_notify" })
    if not ready then
        error("timed out waiting for " .. what .. " on " .. id
            .. (check() and " (state was committed but no notice was delivered)" or " (state is still pending)"), 0)
    end
end

local function settled(job: Map): boolean
    return job.status == "done" or job.status == "dead" or job.status == "cancelled"
        or (job.slot == true and job.status == "pending" and job.scheduled_at == nil)
end

local function wait_jobs(ids: { string }, what: string)
    assert(#ids > 0, "missing Jobs record for " .. what)
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local deadline = time.after("60s")
    local current, err
    repeat
        current = {}
        local done = true
        for _, id in ipairs(ids) do
            local job
            job, err = jobs.get_job(id)
            if err then break end
            current[id] = job or "missing"
            if not job or not settled(job) then done = false end
        end
        if err then break end
        if done then
            ticker:stop()
            return
        end
    until channel.select({ ticks:case_receive(), deadline:case_receive() }).channel == deadline
    ticker:stop()
    assert(not err, M.detail(err))
    error("timed out waiting for " .. what .. ": " .. json.encode(current), 0)
end

-- Work's attachment enrollment reports its final state without a realtime notice.
function M.wait_for(owner_id: string, what: string, check: () -> boolean)
    if check() then return end
    local rows = assert(jobs.list_owner_jobs({ kind = "component", id = owner_id }))
    local ids: { string } = {}
    for _, row in ipairs(rows) do
        if row.slot then ids[#ids + 1] = row.id end
    end
    if #ids > 0 then wait_jobs(ids, what) end
    assert(check(), "Jobs settled before " .. what)
end

function M.moved(board: fixture.Handle, move: Map)
    wait_jobs({ move.job_id :: string }, "move " .. (move.move_id :: string))
    local status = M.call(board, "move_status", { move_id = move.move_id })
    assert(status.status == "done", json.encode(status))
end

function M.packed(board: fixture.Handle, operation_id: string, job_id: string)
    wait_jobs({ job_id }, "pack " .. operation_id)
    local status = M.call(board, "move_status", { operation_id = operation_id })
    assert(status.status == "done", json.encode(status))
end

function M.deleted(board: fixture.Handle, id: string, job_id: string?, start: (() -> ())?)
    local until_at = time.now():add(60 * time.SECOND)
    local function exists(): boolean
        local reply = M.call(board, "components", { component_id = id })
        return #reply.components > 0
    end
    if not job_id then
        M.wait_for_change(id, "component deletion admission", start, function(): boolean
            if not exists() then return true end
            local rows = assert(jobs.list_owner_jobs({ kind = "component", id = id },
                { job_type = "kickside.component:delete_worker" }, 1))
            job_id = rows[1] and rows[1].id or nil
            return job_id ~= nil or not exists()
        end, until_at)
    end
    if not job_id or not exists() then return end
    wait_jobs({ job_id }, "component deletion " .. id)
    assert(not exists(), "component deletion left " .. id .. " present")
end

function M.projection(board: fixture.Handle, kind: string): Map
    local listing = M.call(board, "list_projections", { thread_id = board.id })
    for _, cursor in ipairs(listing.cursors) do
        if cursor.kind == kind then return cursor end
    end
    error("missing projection " .. kind, 0)
end

function M.catch_up(board: fixture.Handle, kind: string, target: integer): Map
    local cursor = M.projection(board, kind)
    return M.call(board, "catch_up_projection", {
        thread_id = board.id, kind = kind, cursor_key = cursor.cursor_key,
        target_seq = target, deadline = time.now():utc():add(60 * time.SECOND):format(time.RFC3339),
        max_ticks = 1000,
    })
end

-- apply runs one command and returns its result.
function M.apply(h: fixture.Handle, ops: { Map }, extra: Map?): (Map?, error?)
    local request: Map = { ops = ops }
    for k, v in pairs(extra or {}) do request[k] = v end
    local out, err = h.call("apply", request)
    return out :: Map?, err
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

return M
