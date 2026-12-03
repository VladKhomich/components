-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local clock = require("clock")
local component = require("component")
local database = require("database")
local failure = require("failure")
local items = require("items")
local persist_types = require("persist_types")
local receipts = require("receipts")
local release_job_repo = require("release_job_repo")
local releases = require("releases")
local schema_plan = require("schema_plan")
local types = require("types")
local writer = require("writer")
local command_types = require("command_types")

local M = {}
local invalid = failure.invalid

-- execute runs an apply request through the write path; import requests come
-- only from catalog import.
local function execute(catalog_id: string, request: types.ApplyRequest, import: boolean, deadline: types.Deadline?): (types.ApplyResult?, error?)
    if #request.items == 0 then return nil, invalid("items required") end
    if #request.items > types.LIMITS.items then return nil, invalid("too many items") end
    local mode = request.mode or "atomic"
    if mode ~= "atomic" and mode ~= "independent" then return nil, invalid("mode must be atomic or independent") end
    local access_err = writer.require_access(catalog_id, import and component.ACCESS.ADMIN or component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    if import then request.import = true end
    local prepared: command_types.Prepared = { refined = {}, links = {} }
    local out, err = writer.run(catalog_id, request.idempotency,
        receipts.apply_fingerprint(request), request.trace_context,
        function(db: persist_types.Executor, catalog: types.CatalogState, _head: integer, settings: types.Policy, deadline_ns: integer): (types.Plan?, error?)
            local conflict = schema_plan.require_generation(request.expected_generation, catalog.generation)
            if conflict then return nil, conflict end
            local planned, perr = items.plan(db, catalog, request, writer.actor_id(), settings, deadline_ns, prepared)
            if perr or not planned then return nil, perr end
            local result = { outcomes = planned.outcomes, applied = planned.ok or mode == "independent" }
            if mode == "atomic" and not planned.ok then return { result = result, events = {} }, nil end
            return { result = result, events = planned.events }, nil
        end, deadline, request.source)
    if err then return nil, err end
    return out :: types.ApplyResult, nil
end

-- apply(catalog_id, { items, mode?, source?, expected_generation?, idempotency? })
function M.apply(catalog_id: string, request: types.ApplyRequest, deadline: types.Deadline?): (types.ApplyResult?, error?)
    if request.import then return nil, invalid("import mode is reserved for catalog import") end
    return execute(catalog_id, request, false, deadline)
end

-- import_items(catalog_id, request) replays exported products during catalog import:
-- the write path with each value's original source kept. Needs ADMIN.
function M.import_items(catalog_id: string, request: types.ApplyRequest, deadline: types.Deadline): (types.ApplyResult?, error?)
    return execute(catalog_id, request, true, deadline)
end

local function run_plan(catalog_id: string, request: types.ReleaseRequest, op: string,
    plan: (persist_types.Executor, types.CatalogState, types.ReleaseRequest, integer) -> (command_types.Planned?, error?), deadline: types.Deadline?): (types.ApplyResult?, error?)
    if #request.items == 0 then return nil, invalid("items required") end
    if #request.items > types.LIMITS.release_items then return nil, invalid("too many items") end
    local access_err = writer.require_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, access_err end
    local out, err = writer.run(catalog_id, request.idempotency, { op = op, items = request.items }, request.trace_context,
        function(db: persist_types.Executor, catalog: types.CatalogState, _head: integer, _settings: types.Policy, deadline_ns: integer): (types.Plan?, error?)
            local planned, perr = plan(db, catalog, request, deadline_ns)
            if perr or not planned then return nil, perr end
            return { result = { outcomes = planned.outcomes, applied = #planned.events > 0 }, events = planned.events,
                receipt_after_fold = planned.receipt_after_fold }, nil
        end, deadline)
    if err then return nil, err end
    return out :: types.ApplyResult, nil
end

-- release(catalog_id, { items = [{ product, expect_version, channels? }], idempotency? })
function M.release(catalog_id: string, request: types.ReleaseRequest, deadline: types.Deadline?): (types.ApplyResult?, error?)
    local out, err = run_plan(catalog_id, request, "release", releases.release, deadline)
    if err or not out then return nil, err end
    for _, outcome in ipairs(out.outcomes) do
        if outcome.request_id and not outcome.job_id then
            return database.with_db(function(db): (types.ApplyResult?, error?)
                local _, jerr = release_job_repo.attach_ids(db, catalog_id, out.outcomes)
                if jerr then return nil, jerr end
                return out, nil
            end)
        end
    end
    return out, nil
end

-- withdraw(catalog_id, { items = [{ product, channels? }], idempotency? })
function M.withdraw(catalog_id: string, request: types.ReleaseRequest): (types.ApplyResult?, error?)
    return run_plan(catalog_id, request, "withdraw", releases.withdraw)
end

return M
