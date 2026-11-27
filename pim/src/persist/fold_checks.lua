-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local evaluate = require("evaluate")
local failure = require("failure")
local jobs = require("jobs")
local narrow = require("narrow")
local persist_types = require("persist_types")
local product_repo = require("product_repo")
local types = require("types")

local M = {}

function M.product(catalog: types.CatalogState, item: types.Product, stamp: types.CheckStamp?, seq: integer): boolean
    if item.is_item ~= 1 or item.state ~= "live" then
        item.checks, item.check_due_seq = nil, nil
    elseif stamp and stamp.generation == catalog.generation then
        item.checks, item.check_due_seq = stamp, nil
    elseif evaluate.has_interactive(catalog.compiled.families[item.family]) then
        item.check_due_seq = seq
        return true
    else
        item.checks, item.check_due_seq = nil, nil
    end
    return false
end

function M.apply(tx: persist_types.Executor, catalog: types.CatalogState, body: types.CheckedBody,
    cache: { [string]: types.Product }): (boolean?, error?)
    if body.generation ~= catalog.generation then return false, nil end
    local item, err = product_repo.load(tx, catalog.catalog_id, cache, body.product_id)
    if err then return nil, err end
    if not item or item.version ~= body.version or item.is_item ~= 1 or item.state ~= "live" then return false, nil end
    local stored, write_err = product_repo.set_checks(tx, catalog.catalog_id, item.product_id, body.version, body.generation, body.findings)
    if write_err or not stored then return nil, write_err end
    item.checks, item.check_due_seq = { generation = body.generation, findings = body.findings }, nil
    return true, nil
end

function M.demand(tx: persist_types.Transaction, dialect: string, catalog_id: string): (string?, error?)
    local job, err = jobs.enqueue_tx(tx, dialect, { namespace = "pim", scope = "checks", key = catalog_id,
        owner_locator = { kind = "component", id = catalog_id }, slot = true, demand = true,
        job_type = "kickside.pim.jobs:checks", immutable_payload = { catalog_id = catalog_id } })
    if err then return nil, failure.coded(err, "checks_enqueue_failed") end
    local id = job and narrow.text(job.id)
    if not id then return nil, failure.corrupt("checks enqueue returned no job id") end
    return id, nil
end

return M
