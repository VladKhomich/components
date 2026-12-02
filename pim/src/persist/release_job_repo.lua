-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Model release intent and frozen page commands survive worker interruptions.
local codec = require("codec")
local types = require("types")
local persist_types = require("persist_types")
local values = require("values")
local sql = require("sql")
local clock = require("clock")
local failure = require("failure")
local jobs = require("jobs")
local M = {}
function M.active(ex: persist_types.Executor, catalog_id: string, model_id: string, version: integer): ({ persist_types.Reference }?, error?)
    local rows, err = ex:query([[SELECT request_id, job_id FROM kickside_pim_release_job
        WHERE catalog_id = $1 AND model_id = $2 AND version = $3 AND status = 'queued']], { catalog_id, model_id, version })
    if err then return nil, failure.coded(err, "internal") end
    local requests: { persist_types.Reference } = {}
    for _, row in ipairs(rows or {}) do
        local request, decode_err = codec.decode_row(row, { request_id = "text", job_id = "text" })
        if decode_err or not request then return nil, decode_err end
        requests[#requests + 1] = { request_id = request.request_id :: string, job_id = request.job_id :: string }
    end
    table.sort(requests, function(a: persist_types.Reference, b: persist_types.Reference): boolean return a.request_id > b.request_id end)
    return requests, nil
end

-- Complete release outcomes using primary-key seeks, once per new job in the batch.
function M.attach_ids(db: persist_types.Executor, catalog_id: string, outcomes: { types.Outcome }): (boolean?, error?)
    local ids: { [string]: string } = {}
    for _, outcome in ipairs(outcomes) do
        local request_id = outcome.request_id
        if request_id and not outcome.job_id then
            if not ids[request_id] then
                local rows, err = db:query("SELECT job_id FROM kickside_pim_release_job WHERE catalog_id = $1 AND request_id = $2",
                    { catalog_id, request_id })
                if err then return nil, failure.coded(err, "internal") end
                if not rows or not rows[1] then
                    return nil, errors.new({ kind = errors.NOT_FOUND, message = "model release request is missing", details = { code = "model_release_absent" } })
                end
                ids[request_id] = rows[1].job_id :: string
            end
            outcome.job_id = ids[request_id]
        end
    end
    return true, nil
end

function M.get(tx: persist_types.Executor, catalog_id: string, request_id: string): (persist_types.Task?, error?)
    local rows, err = tx:query("SELECT * FROM kickside_pim_release_job WHERE catalog_id = $1 AND request_id = $2", { catalog_id, request_id })
    if err then return nil, failure.coded(err, "internal") end
    if not rows or not rows[1] then return nil, errors.new({ kind = errors.NOT_FOUND, message = "model release request is missing", details = { code = "model_release_absent" } }) end
    local r, derr = codec.decode_row(rows[1], { request_id = "text", model_id = "text", root = "int", identity = "json", channels = "json?",
        job_id = "text", after_product = "text", batch = "json?", status = "text", trace_context = "json?" })
    if derr or not r then return nil, derr end
    return { trace_context=r.trace_context :: types.TraceContext?,request_id = r.request_id :: string, model_id = r.model_id :: string, root = r.root :: integer,
        identity = r.identity :: types.JsonObject, channels = r.channels :: { string }?, job_id = r.job_id :: string,
        after_product = r.after_product :: string, batch = r.batch :: types.ReleaseRequest?, status = r.status :: types.ModelReleaseStatus }, nil
end

function M.insert(tx: persist_types.Executor, catalog_id: string, body: types.ModelReleaseBody, job_id: string,
    trace: types.TraceContext?): (boolean?, error?)
    local _, err = tx:execute([[INSERT INTO kickside_pim_release_job
        (catalog_id, request_id, model_id, version, root, identity, channels, job_id, after_product, status, trace_context, created_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, '', 'queued', $9, $10)]],
        { catalog_id, body.request_id, body.product_id, body.version, body.root and 1 or 0, values.canonical(body.identity),
            body.channels and values.canonical(body.channels) or sql.NULL, job_id,
            trace and values.canonical(trace) or sql.NULL, clock.now() })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.freeze(tx: persist_types.Executor, catalog_id: string, request_id: string, batch: types.ReleaseRequest): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_release_job SET batch = $1 WHERE catalog_id = $2 AND request_id = $3",
        { values.canonical(batch), catalog_id, request_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.finish(tx: persist_types.Executor, catalog_id: string, request_id: string): (boolean?, error?)
    local _, err = tx:execute("UPDATE kickside_pim_release_job SET status = 'done', completed_at = $1 WHERE catalog_id = $2 AND request_id = $3 AND status = 'queued'",
        { clock.now(), catalog_id, request_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

function M.advance(ex: persist_types.Executor, catalog_id: string, request_id: string, after: string): (boolean?, error?)
    local _, err = ex:execute([[UPDATE kickside_pim_release_job SET after_product = $1, batch = NULL
        WHERE catalog_id = $2 AND request_id = $3]], { after, catalog_id, request_id })
    if err then return nil, failure.coded(err, "internal") end
    return true, nil
end

-- A finished worker records success itself. A terminal Jobs row without that
-- result, or a missing Jobs row, leaves the request failed or cancelled.
local function settle(tx: persist_types.Transaction, catalog_id: string, rows: { persist_types.Row }): error?
    if #rows == 0 then return nil end
    local ids: { string } = {}
    for i, row in ipairs(rows) do ids[i] = row.job_id :: string end
    local states, err = jobs.get_job_statuses_tx(tx, ids)
    if err then return err end
    if not states then return failure.corrupt("Jobs returned no statuses") end
    for _, row in ipairs(rows) do
        local status = states[row.job_id :: string]
        if status ~= "pending" and status ~= "running" then
            if status ~= nil and status ~= "done" and status ~= "dead" and status ~= "cancelled" then
                return failure.corrupt("unknown model release job status")
            end
            local terminal = status == "cancelled" and "cancelled" or "failed"
            local _, write_err = tx:execute([[UPDATE kickside_pim_release_job SET status = $1, batch = NULL
                WHERE catalog_id = $2 AND request_id = $3 AND status = 'queued']],
                { terminal, catalog_id, row.request_id :: string })
            if write_err then return failure.coded(write_err, "internal") end
        end
    end
    return nil
end

function M.settle_job(tx: persist_types.Transaction, catalog_id: string, job_id: string): error?
    local rows, err = tx:query([[SELECT request_id, job_id FROM kickside_pim_release_job
        WHERE catalog_id = $1 AND status = 'queued' AND job_id = $2]], { catalog_id, job_id })
    if err then return failure.coded(err, "internal") end
    return settle(tx, catalog_id, rows)
end

function M.settle_page(tx: persist_types.Transaction, catalog_id: string, after: string, limit: integer): ({ persist_types.Row }?, error?)
    local rows, err = tx:query([[SELECT request_id, job_id FROM kickside_pim_release_job
        WHERE catalog_id = $1 AND status = 'queued' AND request_id > $2 ORDER BY request_id LIMIT $3]],
        { catalog_id, after, limit })
    if err then return nil, failure.coded(err, "internal") end
    return rows, settle(tx, catalog_id, rows)
end

function M.has_unsettled(db: persist_types.Executor, catalog_id: string): (boolean?, error?)
    local rows, err = db:query([[SELECT request_id FROM kickside_pim_release_job
        WHERE catalog_id = $1 AND status = 'queued' LIMIT 1]], { catalog_id })
    if err then return nil, failure.coded(err, "internal") end
    return #rows > 0, nil
end

return M
