-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Typed shortcuts for harness tests: one-op commands and item reads.
local json = require("json")
local time = require("time")
local channel = require("channel")
local process = require("process")
local jobs = require("jobs")
local fixture = require("fixture")

local M = {}

type Map = { [string]: unknown }
M.Map = Map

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

function M.wait_for(topic: string, what: string, check: () -> boolean)
    local subscriber = "work_planning.fixture." .. topic
    local inbox = assert(process.listen(subscriber))
    assert(process.registry.register(subscriber))
    local deadline = time.after("60s")
    local ready = check()
    while not ready do
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        ready = check()
    end
    assert(process.registry.unregister(subscriber))
    assert(process.unlisten(inbox))
    assert(ready, "timed out waiting for " .. what)
end

function M.wait_for_job(id: string, slot: boolean?)
    local deadline = time.after("60s")
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local last
    repeat
        last = assert(jobs.get_job(id))
        if last.status == "done" or last.status == "dead" or last.status == "cancelled"
            or (slot and last.status == "pending" and last.scheduled_at == nil) then
            ticker:stop()
            assert(last.status ~= "dead" and last.status ~= "cancelled" and last.last_error == nil, json.encode(last))
            return
        end
    until channel.select({ ticks:case_receive(), deadline:case_receive() }).channel == deadline
    ticker:stop()
    error("job " .. id .. " did not settle: " .. json.encode(last))
end

function M.wait_for_plugins(h: fixture.Handle)
    local owned = assert(jobs.list_owner_jobs({ kind = "component", id = h.id }))
    -- Jobs encodes its public identity as length-prefixed namespace, scope and key.
    local identity = ("13:kickside.work7:plugins%d:%s"):format(#h.id, h.id)
    for _, job in ipairs(owned) do
        if job.job_identity == identity then
            M.wait_for_job(job.id, true)
            return
        end
    end
    error("missing plugin reconciliation slot for " .. h.id)
end

function M.ready(h: fixture.Handle): Map
    local request = { plugin = "kickside.work.planning:plugin" }
    local state = M.call(h, "plugin_context", request)
    if state.lifecycle.state == "pending" then
        M.wait_for_plugins(h)
        state = M.call(h, "plugin_context", request)
    end
    assert(state.lifecycle.state == "ready", json.encode(state.lifecycle))
    return state
end

function M.rebuilt(h: fixture.Handle, field: string, value: unknown)
    M.wait_for("component." .. h.id, field .. " rebuild", function(): boolean
        local page = M.call(h, "query", { where = { field = field, op = "eq", value = value }, limit = 1 })
        return page.reindexing == false
    end)
end

local function board_summary(h: fixture.Handle): (Map?, error?)
    local after: integer?
    repeat
        local page, err = h.call("contract_request", {
            contract = "kickside.work:board", method = "list",
            value = { after = after, include_counts = false },
        })
        if err then return nil, err end
        local result = page :: Map
        for _, summary in ipairs(result.boards :: { Map }) do
            if summary.board_id == h.id then return summary, nil end
        end
        after = result.next :: integer?
    until after == nil
    return nil, nil
end

function M.wait_for_board_ready(h: fixture.Handle, prefix: string)
    local summary, err
    M.wait_for("component." .. h.id, "board " .. h.id .. " to become ready", function(): boolean
        summary, err = board_summary(h)
        -- Match the published prefix to the schema the fixture applies.
        return err ~= nil or (summary ~= nil and summary.key_prefix == prefix
            and (summary.status == "ready" or summary.status == "error"))
    end)
    assert(not err, M.detail(err))
    assert(summary and summary.status == "ready", json.encode(summary))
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

-- version is the item's current version.
function M.version(h: fixture.Handle, id: string): integer
    local out, err = M.get(h, id)
    assert(not err and out, M.detail(err))
    return (out.item :: Map).version :: integer
end

return M
