-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local time = require("time")
local channel = require("channel")
local jobs = require("jobs")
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

function M.owner_job(kind: string, id: string, job_type: string?): string
    local rows = assert(jobs.list_owner_jobs({ kind = kind, id = id }, job_type and { job_type = job_type }, 1))
    return assert(rows[1], "missing job for " .. id).id :: string
end

function M.wait_for_job(id: string, ready: (Map) -> boolean)
    local ticker = time.ticker("100ms")
    local ticks = ticker:channel()
    local deadline = time.after("60s")
    repeat
        local job, err = jobs.get_job(id)
        if err then
            ticker:stop()
            error(err)
        end
        if job and ready(job :: Map) then
            ticker:stop()
            return
        end
    until channel.select({ ticks:case_receive(), deadline:case_receive() }).channel == deadline
    ticker:stop()
    error("job " .. id .. " did not reach the expected state", 0)
end

function M.plugins_settled(board_id: string)
    M.wait_for_job(M.owner_job("component", board_id, "kickside.work.jobs:plugins"), function(job): boolean
        return job.status == "pending" and job.scheduled_at == nil
    end)
end

-- Wait for Work to hand the attachment to Component, then for deletion to finish.
function M.deleted(board_id: string, id: string)
    M.plugins_settled(board_id)
    local function exists(): boolean
        return #assert(component.list_system({ component_ids = { id }, limit = 1 })) ~= 0
    end
    if not exists() then return end
    M.wait_for_job(M.owner_job("component", id, "kickside.component:delete_worker"), function(job): boolean
        return job.status == "done"
    end)
    assert(not exists(), "deletion job left attachment " .. id .. " present")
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
