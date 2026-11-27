-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local consts = require("consts")
local failure = require("failure")
local jobs = require("jobs")
local narrow = require("narrow")
local persist_types = require("persist_types")
local product_repo = require("product_repo")
local release_job_repo = require("release_job_repo")
local release_repo = require("release_repo")
local types = require("types")

local M = {}

function M.apply(tx: persist_types.Executor, catalog: types.CatalogState, event: types.ReleaseEvent): error?
    local b = event.body
    local catalog_id = catalog.catalog_id
    local _, err = release_repo.insert(tx, catalog_id, b, event.seq)
    if err then return err end
    if b.snapshot.links then
        _, err = asset_repo.release(tx, catalog_id, b.release_id, b.snapshot.links)
        if err then return err end
    end
    local _, product_err = product_repo.set_release(tx, catalog_id, b.product_id, b.release_id)
    if product_err then return product_err end
    for _, id in ipairs(b.channels or {}) do
        _, err = release_repo.publish(tx, catalog_id, id, b.product_id, b.release_id, "published", event.seq)
        if err then return err end
    end
    return nil
end

function M.withdraw(tx: persist_types.Executor, catalog_id: string, event: types.WithdrawEvent): error?
    local channels: { [string]: boolean } = {}
    for _, id in ipairs(event.body.channels or {}) do channels[id] = true end
    local _, err = release_repo.unpublish_where(tx, catalog_id, "product_id", event.body.product_id, channels, event.seq)
    return err
end

function M.request_model_release(tx: persist_types.Transaction, dialect: string, catalog_id: string, event: types.ModelReleaseEvent,
    trace: types.TraceContext?): (string?, error?)
    local body = event.body
    local job, err = jobs.enqueue_tx(tx, dialect, { namespace = "pim", scope = "release_model:" .. catalog_id,
        key = body.product_id .. ":" .. body.version, owner_locator = { kind = "component", id = catalog_id },
        job_type = consts.RELEASE_OWNER, max_attempts = 5, trace_context = trace,
        immutable_payload = { catalog_id = catalog_id, request_id = body.request_id } })
    if err then return nil, err end
    local job_id = job and narrow.text(job.id)
    if not job_id then return nil, failure.corrupt("release enqueue returns no job id") end
    local _, insert_err = release_job_repo.insert(tx, catalog_id, body, job_id, trace)
    if insert_err then return nil, insert_err end
    return job_id, nil
end

return M
