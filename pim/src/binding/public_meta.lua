-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Publishes a catalog's public meta (counts, generation, rebuild state) on its
-- component after projection commits, so lists and UIs render from component meta.
local component = require("component")
local consts = require("consts")
local funcs = require("funcs")
local database = require("database")
local catalog_repo = require("catalog_repo")
local proposal_repo = require("proposal_repo")
local narrow = require("narrow")
local jobs = require("jobs")
local retention_notifier = require("retention_notifier")
local persist_types = require("persist_types")
local types = require("types")
local failure = require("failure")
local binding_types = require("binding_types")

local M = {}


function M.publish(input: binding_types.Input): (binding_types.Published?, error?)
    local catalog_id = input.thread_id
    if not catalog_id or catalog_id == "" then
        return nil, failure.invalid("catalog id is required", { code = "catalog_id_required" })
    end
    local result, err = database.with_db(function(ex: persist_types.Executor): (binding_types.Counts?, error?)
        local catalog, read_err = catalog_repo.get(ex, catalog_id)
        if read_err or not catalog then return nil, read_err end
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
    local ok, serr = component.set_meta(catalog_id, fields, {
        trusted_runtime = true, delete_keys = rebuild_error == nil and { "rebuild_error" } or nil,
    })
    if not ok then return nil, serr and failure.coded(serr, "catalog_meta_write_failed") or failure.corrupt("catalog meta write returned no result") end
    local committed_seq = input.range and narrow.int(input.range.to_seq)
    if committed_seq then
        for _, event in ipairs(input.events or {}) do
            if event.type == consts.EVENTS.MODEL_RELEASE_REQUESTED then
                local seq = narrow.int(event.seq)
                if seq and seq <= committed_seq then
                    local _, notify_err = retention_notifier.notify({ kind = "owner_eligibility_changed" })
                    if notify_err then return nil, notify_err end
                    break
                end
            end
        end
    end
    return { published = true }, nil
end

-- after_commit is the projection's post-commit hook; it publishes under the
-- trusted meta policy of publish_meta.
function M.after_commit(input: binding_types.Input): (binding_types.Published?, error?)
    local out, err = funcs.call("kickside.pim.binding:publish_meta", input)
    return out :: binding_types.Published?, err
end

return M
