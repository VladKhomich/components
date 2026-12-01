-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Typed shortcuts for harness tests: one-item commands and product reads.
local types = require("types")
local fixture = require("fixture")
local jobs = require("jobs")
local job_wait = require("job_wait")

local M = {}

function M.copy(value: unknown): unknown
    if type(value) ~= "table" then return value end
    local out: { [unknown]: unknown } = {}
    for key, item in pairs(value :: { [unknown]: unknown }) do out[key] = M.copy(item) end
    return out
end

-- get reads a live product by sku, or returns the read error.
function M.get(h: fixture.Handle, sku: string, context: types.Ctx?): (types.GetResult?, error?)
    local out, err = h.call("get", { product = { sku = sku }, context = context })
    return out :: types.GetResult?, err
end

function M.version(h: fixture.Handle, sku: string): integer
    local got = assert(M.get(h, sku))
    return got.product.version
end

-- apply runs one command and returns its result.
function M.apply(h: fixture.Handle, items: { types.ApplyItem }, mode: string?): (types.ApplyResult?, error?)
    local out, err = h.call("apply", { items = items, mode = mode })
    return out :: types.ApplyResult?, err
end

-- one applies a single item and returns its outcome.
function M.one(h: fixture.Handle, item: types.ApplyItem): types.Outcome
    local out, err = M.apply(h, { item })
    assert(not err and out, tostring(err))
    return out.outcomes[1]
end

-- set writes one value on the current version of sku.
function M.set(h: fixture.Handle, sku: string, attr: string, value: unknown, ctx: types.Ctx?): types.Outcome
    return M.one(h, { product = { sku = sku }, expect_version = M.version(h, sku), set = { { attr = attr, ctx = ctx, value = value } } })
end

function M.query(h: fixture.Handle, request: unknown): types.QueryResult
    local out, err = h.call("query", request)
    assert(not err and out, tostring(err))
    return out :: types.QueryResult
end

function M.count(h: fixture.Handle, request: unknown): integer
    return #M.query(h, request).items
end

function M.rebuilt(h: fixture.Handle)
    if not M.query(h, { limit = 1 }).rebuilding then return end
    local jobs_for_catalog = assert(jobs.list_owner_jobs({ kind = "component", id = h.id },
        { job_type = "kickside.pim.jobs:rebuild" }, 1))
    local job = job_wait.settled(assert(jobs_for_catalog[1], "catalog has no rebuild job").id, 20, true)
    assert(not M.query(h, { limit = 1 }).rebuilding, tostring(job.last_error or job.status))
end

function M.checked(h: fixture.Handle)
    local jobs_for_catalog = assert(jobs.list_owner_jobs({ kind = "component", id = h.id },
        { job_type = "kickside.pim.jobs:checks" }, 1))
    local queued = jobs_for_catalog[1]
    if queued then
        local job = job_wait.settled(queued.id, 20, true)
        assert(job.status == "pending" and not job.last_error, tostring(job.last_error or job.status))
    end
end

return M
