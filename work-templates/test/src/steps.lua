-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local time = require("time")
local channel = require("channel")
local jobs = require("jobs")
local process = require("process")
local registry = require("registry")
local fixture = require("fixture")
local delivery_identity = require("delivery_identity")

type Map = { [string]: unknown }
type Call = (string, unknown) -> (unknown, error?)
local M = {}

local CONTRACT = "kickside.work.templates:templates"
local PLUGIN = "kickside.work.templates:plugin"
local ACTION = "kickside.work.templates:action"

function M.detail(err: unknown): string
    if err == nil then return "no error" end
    return tostring(err) .. " " .. json.encode((err :: error):details() or {})
end

function M.call(h: fixture.Handle, method: string, input: unknown): Map
    local out, err = h.call(method, input)
    assert(not err and out, M.detail(err))
    return out :: Map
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

-- plugins_settled waits until every job slot the board owns is idle, the attachment lifecycle slot among them.
function M.plugins_settled(board_id: string)
    local ids: { string } = {}
    for _, row in ipairs(assert(jobs.list_owner_jobs({ kind = "component", id = board_id }))) do
        if row.slot then ids[#ids + 1] = row.id end
    end
    assert(#ids > 0, "missing attachment lifecycle job for " .. board_id)
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local deadline = time.after("60s")
    local current: { [string]: unknown } = {}
    local err
    repeat
        local idle = true
        for _, id in ipairs(ids) do
            local job
            job, err = jobs.get_job(id)
            if err then break end
            current[id] = job or "missing"
            if not job or job.status ~= "pending" or job.scheduled_at ~= nil then idle = false end
        end
        if err then break end
        if idle then
            ticker:stop()
            for _, job in pairs(current) do
                local settled = job :: Map
                assert(not settled.last_error, tostring(settled.last_error))
            end
            return
        end
    until channel.select({ ticks:case_receive(), deadline:case_receive() }).channel == deadline
    ticker:stop()
    error("jobs of " .. board_id .. " did not settle: " .. (err and M.detail(err) or json.encode(current)), 0)
end

function M.detached(h: fixture.Handle, id: string)
    M.plugins_settled(h.id)
    local result, err = h.call("components", { component_id = id })
    assert(result, M.detail(err))
    local rows = result :: { Map }
    assert(not rows[1] or rows[1].deleting_at, "attachment was not handed off for deletion: " .. id)
end

local function allow_notices(resource: string)
    local policy = assert(registry.get("app:realtime_notices"))
    policy.data.policy.resources = { resource }
    local changes = assert(registry.snapshot()):changes()
    changes:update(policy)
    assert(changes:apply())
end

function M.wait_for_board(id: string, description: string, start: () -> (), ready: () -> boolean)
    local name = "work.templates.fixture.component." .. id
    local inbox = assert(process.listen(name))
    assert(process.registry.register(name))
    allow_notices(assert(process.pid()))
    local deadline = time.after("60s")
    start()
    local observed = ready()
    while not observed do
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        observed = ready()
    end
    assert(process.registry.unregister(name))
    process.unlisten(inbox)
    allow_notices("app:realtime_notify")
    if not observed then
        error("timed out waiting for " .. description
            .. (ready() and " (state committed without a notice)" or " (state is pending)"), 0)
    end
end

function M.apply(h: fixture.Handle, ops: { Map }, extra: Map?): (Map?, error?)
    local request: Map = { ops = ops }
    for k, v in pairs(extra or {}) do request[k] = v end
    local out, err = h.call("apply", request)
    return out :: Map?, err
end

function M.get(h: fixture.Handle, id: string, include: { string }?): (Map?, error?)
    local out, err = h.call("get", { item = { id = id }, include = include })
    return out :: Map?, err
end

function M.invoke(call: Call, method: string, input: Map): (unknown, error?)
    return call("contract_request", { contract = CONTRACT, method = method, value = input })
end

function M.activate(h: fixture.Handle): string
    assert(h.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))
    local state = M.call(h, "plugin_context", { plugin = PLUGIN })
    if state.lifecycle.state == "pending" then
        M.plugins_settled(h.id)
        state = M.call(h, "plugin_context", { plugin = PLUGIN })
    end
    assert(state.lifecycle.state == "ready", "Templates attachment did not become ready")
    return assert(state.attachment_id) :: string
end

function M.publish(h: fixture.Handle, title: string, values: Map?): Map
    local result, err = M.invoke(h.call, "publish", { board_id = h.id, template_id = "weekly", title = title,
        override_fields = { "title" }, preset = { op = "create", type = "task", values = values or { title = title } } })
    assert(result, M.detail(err))
    return result :: Map
end

function M.instantiate(h: fixture.Handle, template: Map, key: string, overrides: Map?): (unknown, error?)
    return M.invoke(h.call, "instantiate", { board_id = h.id, template_id = "weekly", version = template.version,
        key = key, overrides = overrides })
end

function M.deliver(h: fixture.Handle, template: Map, occurrence: string, attempt: integer, caller: Call?): Map
    local origin = "fixture-automation"
    local keys = delivery_identity.keys({ automation_id = origin, drive_key = "weekly" },
        { item_key = occurrence, dedup_key = occurrence, op = "upsert", attempt_generation = attempt })
    local result, err = (caller or h.call)("contract_request", { contract = "kickside.data:writable", binding = ACTION, method = "write",
        value = { config = { board_id = h.id, template_id = "weekly", version = template.version },
            input = { overrides = { title = "Recurring result" } }, sink_op = "upsert",
            identity_key = keys.identity_key, idempotency_key = keys.idempotency_key, origin = origin } })
    assert(result, M.detail(err))
    return result :: Map
end

return M
