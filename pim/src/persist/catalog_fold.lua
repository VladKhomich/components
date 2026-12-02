-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local asset_repo = require("asset_repo")
local catalog_repo = require("catalog_repo")
local consts = require("consts")
local derived_repo = require("derived_repo")
local driver = require("driver")
local failure = require("failure")
local fold = require("fold")
local fold_checks = require("fold_checks")
local fold_products = require("fold_products")
local fold_releases = require("fold_releases")
local fold_schema = require("fold_schema")
local fold_terms = require("fold_terms")
local history = require("history")
local item_index = require("item_index")
local jobs = require("jobs")
local persist_types = require("persist_types")
local proposal_repo = require("proposal_repo")
local receipt_repo = require("receipt_repo")
local release_job_repo = require("release_job_repo")
local rebuild_repo = require("rebuild_repo")
local schema_cleanup = require("schema_cleanup")
local types = require("types")
local domain_types = require("domain_types")

local M = {}
local function configure_plugin(tx: persist_types.Executor, catalog: types.CatalogState,
    event: domain_types.ConfiguredEvent | domain_types.RebuildEvent): error?
    local plugin = event.body.plugin
    local intent = fold.plugin_configured(catalog.plugin_state[plugin], event)
    if not intent then return nil end
    catalog.plugin_state[plugin] = intent
    local _, err = catalog_repo.set_plugin_state(tx, catalog.catalog_id, catalog.plugin_state)
    return err
end

-- Schema cleanup and item recomputation share the row budget.
function M.fold(tx: persist_types.Transaction, dialect: string, catalog_id: string, events: { types.RawEvent }, to_seq: integer,
    row_budget: integer, receipt_days: integer): (persist_types.FoldResult?, error?)
    local catalog, err = catalog_repo.get(tx, catalog_id, dialect)
    if err then return nil, err end
    local applied = catalog and catalog.applied_seq or 0
    local result: persist_types.FoldResult = { last_seq = to_seq, prior_seq = applied, jobs = {} }
    local receipts: { persist_types.FoldReceipt } = {}
    local history_rows: { persist_types.SqlParams } = {}
    local batch: persist_types.Batch = { cache = {}, ids = {}, rows = 0, derived = {}, usage = {}, products = 0, items = 0, trashed = 0,
        product_writes = {}, product_inserts = false, checks_work = false, prefetched = {}, prefetched_through = 0 }
    local pending = false
    local plugin_work = false
    local stopped, fold_err = driver.run(events, { applied = applied, budget = row_budget, accepts = fold.KINDS,
        rows = function(): integer return batch.rows end,
        pending = function(): boolean return pending end,
        apply = function(step: types.FoldStep, index: integer): error?
            local event = fold.typed(step)
            if not event then return failure.corrupt("unexpected catalog event " .. step.type) end
            local body = step.body :: { receipt: types.Receipt?, at: string? }
            if body.receipt then
                receipts[#receipts + 1] = { seq = step.seq, receipt = body.receipt, at = body.at :: string }
            end

            if event.kind ~= "schema" and not catalog then return failure.corrupt("catalog event before its schema") end
            if event.kind == "plugin_configured" or event.kind == "plugin_rebuild" then
                plugin_work = plugin_work or event.kind == "plugin_configured" or not event.body.checks_only
                if event.kind == "plugin_rebuild" and event.body.checks then
                    local _, rescan_err = catalog_repo.set_checks_rescan(tx, catalog_id, "")
                    if rescan_err then return rescan_err end
                    batch.checks_work = true
                end
                return configure_plugin(tx, catalog :: types.CatalogState, event)
            elseif event.kind == "rebuild_completed" then
                local current = catalog :: types.CatalogState
                if current.rebuild_seq == event.body.rebuild_seq then
                    return rebuild_repo.finish(tx, current)
                end
                return nil
            elseif event.kind == "proposal_submitted" then
                local _, submit_err = proposal_repo.submit(tx, catalog_id, event.body)
                return submit_err
            elseif event.kind == "proposal_decided" then
                local _, decide_err = proposal_repo.decide(tx, catalog_id, event.body)
                return decide_err
            elseif event.kind == "asset_reserved" then
                local _, reserve_err = asset_repo.reserve(tx, catalog_id, event.body.asset_id, event.body.lease_until)
                return reserve_err
            elseif event.kind == "assets_reaping" then
                local _, fence_err = asset_repo.fence(tx, catalog_id, event.body.ids)
                return fence_err
            end

            if event.kind == "checked" then
                local flush_err = fold_products.flush(tx, catalog_id, batch)
                if flush_err then return flush_err end
                local applied_check, check_err = fold_checks.apply(tx, catalog :: types.CatalogState, event.body, batch.cache)
                if applied_check then fold_products.mark(batch, event.body.product_id) end
                return check_err
            end

            local folded_event = event :: types.FoldEvent
            local apply_err: error?
            if folded_event.kind ~= "created" and folded_event.kind ~= "product" then
                apply_err = fold_products.flush(tx, catalog_id, batch)
                if apply_err then return apply_err end
            elseif folded_event.type == consts.EVENTS.PRODUCT_CHANGED and index > batch.prefetched_through then
                apply_err = fold_products.prefetch_edits(tx, catalog_id, batch, events, index, step.body)
                if apply_err then return apply_err end
            end

            if folded_event.kind == "schema" then
                if catalog then
                    local cleaned, cleanup_err = schema_cleanup.run(tx, catalog, folded_event, math.max(0, row_budget - batch.rows))
                    if cleanup_err or not cleaned then return cleanup_err end
                    batch.rows = batch.rows + cleaned.rows
                    if cleaned.more then
                        local _, pending_err = catalog_repo.schema_work_pending(tx, catalog_id, folded_event.seq)
                        if pending_err then return pending_err end
                        pending = true
                        return nil
                    end
                    plugin_work = plugin_work or next(catalog.compiled.plugins) ~= nil
                end
                local job: string?
                catalog, job, apply_err = fold_schema.apply(tx, dialect, catalog, catalog_id, folded_event)
                if job then result.rebuild_job = job end
                plugin_work = plugin_work or next(folded_event.body.compiled.plugins) ~= nil
            elseif not catalog then
                return failure.corrupt("catalog event before its schema")
            elseif folded_event.kind == "model_release" then
                local job: string?
                job, apply_err = fold_releases.request_model_release(tx, dialect, catalog_id, folded_event, step.trace_context)
                if job then result.jobs[#result.jobs + 1] = job end
            elseif folded_event.kind == "term" then
                local job, rebuild: string?
                job, rebuild, apply_err = fold_terms.apply(tx, dialect, catalog, folded_event, step.trace_context)
                if job then result.jobs[#result.jobs + 1] = job end
                if rebuild then result.rebuild_job = rebuild end
            elseif folded_event.kind == "product" or folded_event.kind == "created" then
                apply_err = fold_products.apply(tx, catalog, folded_event, batch)
            elseif folded_event.kind == "release" then
                apply_err = fold_releases.apply(tx, catalog, folded_event)
            elseif folded_event.kind == "withdraw" then
                apply_err = fold_releases.withdraw(tx, catalog_id, folded_event)
            end
            if apply_err then return apply_err end
            local entry, history_err = fold.history_entry(catalog_id, folded_event)
            if history_err or not entry then return history_err end
            history.collect(history_rows, entry.stamp, entry.changes)
            return nil
        end })
    if fold_err then return nil, fold_err end
    if stopped then result.last_seq = stopped end
    if not catalog then return result, nil end
    local current: types.CatalogState = catalog

    err = fold_products.flush(tx, catalog_id, batch)
    if err then return nil, err end
    local active: { [integer]: boolean } = {}
    for _, attr in pairs(current.compiled.attributes) do active[attr.id] = true end
    for id in pairs(batch.usage) do if not active[id] then batch.usage[id] = nil end end
    local _: boolean?
    _, err = derived_repo.flush(tx, catalog_id, current.compiled, batch)
    if not err then _, err = derived_repo.flush_usage(tx, catalog_id, batch.usage) end
    if not err then _, err = history.write(tx, history_rows) end
    if not err then err = item_index.recompute(tx, dialect, current, batch.ids, batch.cache) end
    if err then return nil, err end
    if result.last_seq > current.applied_seq then
        _, err = catalog_repo.advance_applied(tx, catalog_id, result.last_seq, batch)
        if err then return nil, err end
    end
    for _, entry in ipairs(receipts) do
        if entry.seq > result.last_seq then break end
        local receipt, first_seq = entry.receipt, entry.seq
        if receipt.after_fold then
            local outcomes = (receipt.result :: types.JsonObject).outcomes :: { types.Outcome }
            local _, attach_err = release_job_repo.attach_ids(tx, catalog_id, outcomes)
            if attach_err then return nil, attach_err end
            first_seq = first_seq - (receipt.event_count :: integer) + 1
        end
        _, err = receipt_repo.record(tx, catalog_id, receipt, first_seq, entry.at, receipt_days)
        if err then return nil, err end
    end
    if batch.checks_work then
        local job, check_err = fold_checks.demand(tx, dialect, catalog_id)
        if check_err or not job then return nil, check_err end
        result.jobs[#result.jobs + 1] = job
    end
    if plugin_work then
        local job, job_err = jobs.enqueue_tx(tx, dialect, { namespace = "pim", scope = "plugins", key = catalog_id,
            owner_locator = { kind = "component", id = catalog_id }, slot = true, demand = true,
            job_type = "kickside.pim.jobs:plugins", immutable_payload = { catalog_id = catalog_id } })
        if job_err then return nil, job_err end
        if not job or not job.id then return nil, failure.corrupt("plugin enqueue returned no job id") end
        result.jobs[#result.jobs + 1] = job.id
    end
    return result, nil
end

return M
