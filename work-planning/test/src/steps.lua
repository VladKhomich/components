-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Typed shortcuts for harness tests: one-op commands and item reads.
local json = require("json")
local time = require("time")
local channel = require("channel")
local process = require("process")
local component = require("component")
local sql = require("sql")
local funcs = require("funcs")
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

function M.retention_run(): Map
    local out, err = funcs.call("kickside.work.jobs:owner", {})
    assert(not err, M.detail(err))
    local result = out :: Map
    assert(result.success == true, M.detail(result.error))
    return result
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

function M.wait_for(owner_id: string, what: string, check: () -> boolean)
    local listener = "kickside.core.jobs:lease_release_listener"
    local inbox = assert(process.listen("kickside.jobs.lease_released"))
    assert(process.registry.register(listener, nil, process.registry.CONSISTENT))
    local deadline = time.after("60s")
    local ready = check()
    while not ready do
        local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
        if selected.channel == deadline then break end
        local owner = selected.value.owner_locator
        if owner and owner.kind == "component" and owner.id == owner_id then ready = check() end
    end
    assert(process.registry.unregister(listener, process.registry.CONSISTENT))
    process.unlisten(inbox)
    assert(ready, "timed out waiting for " .. what)
end

function M.rebuilt(h: fixture.Handle, kind: string)
    local generation: unknown
    M.wait_for(h.id, kind .. " completion", function(): boolean
        generation = generation or M.call(h, "get_schema", {}).generation
        local meta = M.call(h, "get_meta", {}).meta
        return tonumber(meta.generation) == generation and meta.status == "ready"
    end)
end

local function component_exists(id: string): boolean
    return #assert(component.list_system({ component_ids = { id }, limit = 1 })) ~= 0
end

-- deleted waits until the component deletion job has removed the component.
function M.deleted(id: string, what: string?)
    M.wait_for(id, what or "component deletion", function(): boolean return not component_exists(id) end)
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
