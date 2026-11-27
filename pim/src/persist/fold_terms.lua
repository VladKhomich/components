-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local derived_repo = require("derived_repo")
local fold_schema = require("fold_schema")
local jobs = require("jobs")
local merge_repo = require("merge_repo")
local narrow = require("narrow")
local persist_types = require("persist_types")
local term_repo = require("term_repo")
local types = require("types")

local M = {}

-- apply_term stores the term, merge intent and job together in the fold transaction.
local function store(tx: persist_types.Transaction, dialect: string, catalog_id: string, event: types.TermEvent, trace: types.TraceContext?): (string?, error?)
    local b = event.body
    local _, err = term_repo.replace(tx, catalog_id, b, event.seq)
    if err then return nil, err end
    local pending = b.merge
    if not pending then return nil, nil end
    pending.trace_context = trace
    local _, perr = merge_repo.record(tx, pending)
    if perr then return nil, perr end
    local job, jerr = jobs.enqueue_tx(tx, dialect, { namespace = "pim", scope = "merge", key = catalog_id .. ":" .. b.vocabulary .. ":" .. b.code,
        owner_locator = { kind = "component", id = catalog_id }, job_type = consts.MERGE_OWNER, max_attempts = 5, trace_context = trace,
        immutable_payload = { catalog_id = catalog_id, vocabulary = b.vocabulary, from = b.code, into = pending.into } })
    if jerr then return nil, jerr end
    local job_id = job and narrow.text(job.id)
    if not job_id then return nil, errors.new({ details = { code = "internal" }, kind = errors.INTERNAL, message = "merge enqueue returned no job id" }) end
    return job_id, nil
end

function M.apply(tx: persist_types.Transaction, dialect: string, catalog: types.CatalogState, event: types.TermEvent,
    trace: types.TraceContext?): (string?, string?, error?)
    local catalog_id = catalog.catalog_id
    local job, err = store(tx, dialect, catalog_id, event, trace)
    if err then return nil, nil, err end
    local refs, refs_err = derived_repo.has_term_refs(tx, catalog_id, event.body.vocabulary .. ":" .. event.body.code)
    if refs_err then return nil, nil, refs_err end
    if not refs then return job, nil, nil end
    local rebuild, rebuild_err = fold_schema.schedule_rebuild(tx, dialect, catalog_id, event.seq, catalog.pending_columns)
    return job, rebuild, rebuild_err
end

return M
