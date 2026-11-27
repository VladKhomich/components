-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Publishes a catalog's public meta (counts, generation, rebuild state) on its
-- component after projection commits and when a rebuild finishes, so lists and
-- UIs render from component meta. The fold itself only writes PIM tables.
local component = require("component")
local funcs = require("funcs")
local logger = require("logger"):named("kickside.pim.binding.public_meta")
local database = require("database")
local catalog_repo = require("catalog_repo")
local proposal_repo = require("proposal_repo")
local narrow = require("narrow")
local jobs = require("jobs")
local persist_types = require("persist_types")
local types = require("types")
local failure = require("failure")

local M = {}

type Input = { thread_id: string?,projection_only: boolean?,proposal_only: boolean? }
type Published = { published: boolean }
type Counts = { catalog: types.CatalogState, pending: integer? }

function M.publish(input: Input): (Published?, error?)
    local catalog_id = input.thread_id
    if not catalog_id or catalog_id == "" then
        return nil, failure.invalid("catalog id is required", { code = "catalog_id_required" })
    end
    local result, err = database.with_db(function(ex: persist_types.Executor): (Counts?, error?)
        local catalog, read_err = catalog_repo.get(ex, catalog_id)
        if read_err or not catalog then return nil, read_err end
        if input.projection_only then return { catalog = catalog }, nil end
        local pending, count_err = proposal_repo.count_pending(ex, catalog_id)
        if count_err then return nil, count_err end
        return { catalog = catalog, pending = pending }, nil
    end)
    if err then return nil, err end
    if not result then return nil, failure.catalog_not_found() end
    local catalog, pending = result.catalog, result.pending
    local _, aerr = component.validate_access(catalog_id, component.ACCESS.READ)
    if aerr then return nil, failure.coded(aerr, "catalog_access_denied") end
    -- A parked rebuild keeps its failure on the Jobs row; meta shows it until a run succeeds.
    local rebuild_error: string? = nil
    if catalog.rebuild_after ~= nil and catalog.rebuild_job then
        local job, jerr = jobs.get_job(catalog.rebuild_job :: string)
        if jerr then return nil, failure.coded(jerr, "job_unavailable") end
        rebuild_error = job and narrow.text(job.last_error) or nil
    end
    local fields: {[string]:unknown}={ product_count = catalog.product_count, item_count = catalog.item_count,
        trashed_count = catalog.trashed_count, pending_proposal_count = pending, generation = catalog.generation,
        status = catalog.rebuild_after ~= nil and "rebuilding" or "ready",
        rebuild_error = rebuild_error }
    if input.proposal_only then fields={pending_proposal_count=pending} end
    local ok,serr=component.set_meta(catalog_id,fields,{trusted_runtime=true})
    if not ok then return nil, serr and failure.coded(serr, "catalog_meta_write_failed") or failure.corrupt("catalog meta write returned no result") end
    return { published = true }, nil
end

-- after_commit is the projection's post-commit hook; it publishes under the
-- trusted meta policy of publish_meta.
function M.after_commit(input: Input): (Published?, error?)
    local out, err = funcs.call("kickside.pim.binding:publish_meta", { thread_id = input.thread_id, projection_only = true })
    if err or type(out) ~= "table" or type((out :: { [string]: unknown }).published) ~= "boolean" then
        logger:warn("catalog public metadata refresh failed", { catalog_id = input.thread_id, error = err and tostring(err) or "missing result" })
        return { published = false }, nil
    end
    return { published = (out :: { [string]: unknown }).published :: boolean }, nil
end

return M
