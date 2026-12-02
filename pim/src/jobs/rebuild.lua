-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local defaults=require("defaults")
-- Rebuild job: after a schema change that alters resolved values or the item
-- layout, rewrites every item row and drops values of removed attributes. It walks
-- live and trashed products in key order from catalog.rebuild_after in batches,
-- each under the catalog row lock, so projection folds and batches take
-- turns on a row, and stamps each rewritten product with the schema event's
-- seq so feeds report it. A run that fails with a retryable error is retried by
-- Jobs; any other failure parks the slot until the next schema change or the
-- ADMIN rebuild method wakes it.
local jobs = require("jobs")
local budget = require("budget")
local failure = require("failure")
local component = require("component")
local consts = require("consts")
local database = require("database")
local catalog_repo = require("catalog_repo")
local product_repo = require("product_repo")
local rebuild_repo = require("rebuild_repo")
local document = require("document")
local evaluate = require("evaluate")
local fold_checks = require("fold_checks")
local item_index = require("item_index")
local threads = require("threads")
local types = require("types")
local persist_types = require("persist_types")
local jobs_types = require("jobs_types")

local M = {}



-- rewrite rebuilds the next products in one transaction; it answers true when the
-- rebuild is complete.
local function rewrite(catalog_id: string): (jobs_types.Progress?, error?)
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local BATCH=operating.rebuild_rows
    return database.with_tx("rebuild batch", function(tx: persist_types.Transaction, dialect: string): (jobs_types.Progress?, error?)
        local current, cerr = catalog_repo.get(tx, catalog_id, dialect)
        if cerr then return nil, cerr end
        if not current then return { done = true }, nil end
        local ready, rerr = rebuild_repo.prepare(tx, dialect, current, BATCH)
        if rerr then return nil, rerr end
        if not ready then return { done = false }, nil end
        if current.rebuild_after == nil then return { done = true }, nil end
        local rebuild_seq = current.rebuild_seq
        if not rebuild_seq then return nil, failure.corrupt("rebuild has no schema seq") end
        local rows, qerr = rebuild_repo.page(tx, catalog_id, current.rebuild_after :: string, BATCH)
        if qerr or not rows then return nil, qerr end
        local ids: { [string]: boolean } = {}
        local cache: { [string]: types.Product } = {}
        local products: { types.Product } = {}
        local checks_work = false
        for _, r in ipairs(rows) do
            if r.state ~= "purged" then
                local p, perr = product_repo.from_row(r)
                if perr or not p then return nil, perr end
                document.compact(current.compiled, p.document :: types.Document)
                if (p.updated_seq or 0) < rebuild_seq then p.updated_seq = rebuild_seq end
                if p.state == "live" and p.is_item == 1 and not p.check_due_seq
                    and evaluate.has_interactive(current.compiled.families[p.family])
                    and (not p.checks or p.checks.generation ~= current.generation) then
                    p.check_due_seq = rebuild_seq
                    checks_work = true
                end
                products[#products + 1] = p
                cache[p.product_id] = p
                ids[p.product_id] = true
            end
        end
        local _, err = product_repo.write(tx, catalog_id, products, false)
        if not err then err = item_index.recompute(tx, dialect, current, ids, cache) end
        if err then return nil, err end
        local checks_job: string?
        if checks_work then
            checks_job, err = fold_checks.demand(tx, dialect, catalog_id)
            if err then return nil, err end
        end
        if #rows == BATCH then
            local _, aerr = rebuild_repo.advance(tx, catalog_id, rows[#rows].product_id :: string)
            if aerr then return nil, aerr end
            return { done = false, checks_job = checks_job }, nil
        end
        return { done = false, completed_seq = rebuild_seq, checks_job = checks_job }, nil
    end)
end

-- The job runs each rebuild batch as the catalog's execution identity.
function M.batch(input: types.JobCatalogInput): (types.JobBatchResult?, error?)
    local _, access_err = component.validate_access(input.catalog_id, component.ACCESS.ADMIN)
    if access_err then return nil, failure.coded(errors.wrap(access_err, "rebuild catalog access"), "component_access_denied") end
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, input.catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local deadline, derr = budget.deadline(input.deadline)
    if derr or not deadline then return nil, derr end
    if not budget.enough(deadline, operating.command_deadline_ms) then return { done = false }, nil end
    local progress, berr = rewrite(input.catalog_id)
    if berr or not progress then return nil, berr end
    if progress.checks_job then
        local _, wake_err = jobs.wake_job(progress.checks_job, { control = true, ensure_due = true })
        if wake_err then return nil, wake_err end
    end
    if progress.completed_seq then
        local client, open_err = threads.open()
        if open_err or not client then return nil, open_err end
        local seq, append_err = threads.append(client, input.catalog_id, { {
            type = consts.EVENTS.REBUILD_COMPLETED, body = { rebuild_seq = progress.completed_seq },
            external = { external_source = "pim.rebuild", external_id = tostring(progress.completed_seq) },
        } })
        if append_err or not seq then return nil, append_err end
        local _, catch_err = threads.catch_up(client, input.catalog_id, consts.PROJECTION_KIND, deadline, seq)
        if catch_err then return nil, catch_err end
    end
    return { done = progress.done }, nil
end


-- run answers a malformed invocation with a native error; a deterministic
-- failure of the work parks with its record, so the slot waits for the next
-- schema change or the ADMIN rebuild wake (Jobs classifies failures by kind, so
-- the worker answers park itself); a retryable failure returns to Jobs.
function M.run(input: jobs_types.CatalogJobInput): (jobs_types.RebuildRunResult | jobs_types.Parked | nil, error?)
    local job = input.job
    local catalog_id = input.payload and input.payload.catalog_id
    if not job or type(catalog_id) ~= "string" then
        return nil, errors.new({ kind = errors.INVALID, retryable = false, message = "rebuild job is malformed", details = { code = "rebuild_job_invalid" } })
    end
    local operating, oerr = database.with_db(function(ex)
        return defaults.catalog_policy(ex, catalog_id)
    end)
    if oerr or not operating then return nil,oerr end
    local deadline, deadline_err = budget.deadline(job.deadline)
    if deadline_err or not deadline then return nil, deadline_err end
    local identity, err = budget.identity(catalog_id)
    local out: jobs_types.RebuildRunResult? = nil
    if not err then
        out, err = budget.run(job, deadline, operating, identity, consts.REBUILD_BATCH, consts.REBUILD_OWNER,
            { catalog_id = catalog_id, deadline = job.deadline }, { rebuilt = true })
    end
    if err then
        if err:retryable() == false then
            local cause = (err:details() or {}).cause
            local message = type(cause) == "table" and type(cause.message) == "string" and cause.message or err:message()
            return { park = true, record = { status = "failed", error = message } }, nil
        end
        return nil, err
    end
    return out, nil
end

return M
