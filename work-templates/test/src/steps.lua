-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local time = require("time")
local channel = require("channel")
local process = require("process")
local sql = require("sql")
local core_prune = require("core_prune")
local component = require("component")
local fixture = require("fixture")

type Map = { [string]: unknown }
local M = {}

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

function M.prune_events(db: sql.DB, board_id: string): integer
    local pruned = assert(core_prune.prune_thread(db, board_id, { cutoff = time.now():add(24 * time.HOUR):utc():format("2006-01-02T15:04:05.000000000Z") }))
    return pruned.max_pruned_seq :: integer
end

function M.wait_for(what: string, check: () -> boolean, until_at: time.Time?)
    local meta = "work.fixture.realtime"
    local lease = "kickside.core.jobs:lease_release_listener"
    local updates = assert(process.listen(meta))
    local releases = assert(process.listen("kickside.jobs.lease_released"))
    assert(process.registry.register(meta))
    assert(process.registry.register(lease, nil, process.registry.CONSISTENT))
    local deadline = time.after(until_at and until_at:sub(time.now()) or 60 * time.SECOND)
    local ready = check()
    while not ready do
        local selected = channel.select({ updates:case_receive(), releases:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        ready = check()
    end
    assert(process.registry.unregister(lease, process.registry.CONSISTENT))
    assert(process.registry.unregister(meta))
    process.unlisten(updates)
    process.unlisten(releases)
    assert(ready, "timed out waiting for " .. what)
end

local function component_exists(id: string): boolean
    return #assert(component.list_system({ component_ids = { id }, limit = 1 })) ~= 0
end

-- deleted waits until the component deletion job has removed the component.
function M.deleted(id: string, what: string?)
    M.wait_for(what or "component deletion", function(): boolean return not component_exists(id) end)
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

return M
