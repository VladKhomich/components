-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_repo = require("catalog_repo")
local clock = require("clock")
local consts = require("consts")
local failure = require("failure")
local evaluate = require("evaluate")
local fold = require("fold")
local jobs = require("jobs")
local json = require("json")
local layout = require("layout")
local narrow = require("narrow")
local persist_types = require("persist_types")
local product_repo = require("product_repo")
local types = require("types")

local M = {}

local REBUILD = consts.REBUILD_OWNER
-- schedule_rebuild marks the catalog for rebuild from the schema event at seq and
-- demands the rebuild slot in the fold's transaction; the caller wakes the job
-- after commit.
function M.schedule_rebuild(tx: persist_types.Transaction, dialect: string, catalog_id: string, seq: integer, pending: { string }): (string?, error?)
    local job, jerr = jobs.enqueue_tx(tx, dialect, { namespace = "pim", scope = "rebuild", key = catalog_id,
        owner_locator = { kind = "component", id = catalog_id }, slot = true, demand = true,
        job_type = REBUILD, immutable_payload = { catalog_id = catalog_id } })
    if jerr then return nil, jerr end
    local job_id = job and narrow.text(job.id)
    if not job_id then return nil, errors.new({ details = { code = "internal" }, kind = errors.INTERNAL, message = "rebuild enqueue returned no job id" }) end
    local _, err = catalog_repo.schedule_rebuild(tx, catalog_id, seq, job_id, pending)
    if err then return nil, err end
    return job_id, nil
end

function M.apply(tx: persist_types.Transaction, dialect: string, catalog: types.CatalogState?, catalog_id: string,
    event: types.SchemaEvent): (types.CatalogState?, string?, error?)
    local body = event.body
    local compiled: types.Compiled = body.compiled
    local stamp = clock.now()
    local encoded, encode_err = json.encode(compiled)
    if encode_err then return nil, nil, failure.coded(encode_err, "internal") end
    if not encoded then return nil, nil, failure.corrupt("compiled schema did not encode") end
    local _: boolean?
    local err: error?
    local job: string? = nil
    if not catalog then
        local names, names_err = layout.names(catalog_id)
        if not names then return nil, nil, names_err end
        err = layout.create(tx, dialect, { names = names, layout = compiled.layout })
        if err then return nil, nil, err end
        _, err = catalog_repo.insert(tx, { catalog_id = catalog_id, generation = body.generation, compiled = encoded,
            digest = compiled.digest, layout_digest = compiled.layout_digest, item_table = names.base, seq = event.seq, at = stamp })
    else
        local prev = catalog.compiled
        local populated = false
        if prev.digest ~= compiled.digest then
            local present, perr = product_repo.populated(tx, catalog_id)
            if perr then return nil, nil, perr end
            populated = present == true
        end
        local storage = catalog.rebuild_storage
        if not layout.same(prev.layout, compiled.layout) then
            if not populated and not storage then
                -- An empty catalog can adopt the new layout immediately.
                local generated, layout_err = layout.of(catalog.item_table, compiled.layout)
                if not generated then return nil, nil, layout_err end
                err = layout.drop(tx, generated.names)
                if not err then err = layout.create(tx, dialect, generated) end
                if err then return nil, nil, err end
            else
                storage = storage or { active = prev.layout }
                local other = storage.other
                if other and not layout.same(other.layout, compiled.layout) then other.retired_after = other.retired_after or "" end
            end
        end
        _, err = catalog_repo.update_generation(tx, catalog_id, { generation = body.generation, compiled = encoded,
            digest = compiled.digest, layout_digest = compiled.layout_digest, at = stamp }, storage)
        if not err and prev.digest ~= compiled.digest and (populated or storage) then
            local changed: { [string]: boolean } = fold.readiness_changed(prev, compiled)
            for _, family in pairs(compiled.families) do
                if evaluate.has_interactive(family) then
                    for _, requirement in ipairs(family.requirements) do changed[requirement.id :: string] = true end
                end
            end
            local pending = layout.pending_columns(prev.layout, compiled.layout, catalog.pending_columns, changed)
            job, err = M.schedule_rebuild(tx, dialect, catalog_id, event.seq, pending)
        end
    end
    if err then return nil, nil, err end
    _, err = catalog_repo.insert_generation(tx, { catalog_id = catalog_id, generation = body.generation,
        declaration = body.declaration, compiled = encoded, digest = compiled.digest, class = body.class,
        actor = body.actor or "", seq = event.seq, at = stamp })
    if err then return nil, nil, err end
    local _, completed = catalog_repo.schema_work_done(tx, catalog_id)
    if completed then return nil, nil, completed end
    local desired, intent_err = fold.plugin_intents(catalog_id, catalog and catalog.plugin_state or {},
        compiled.plugins, body.generation, event.seq, body.plugin_configs)
    if intent_err or not desired then return nil, nil, intent_err end
    local _, derr = catalog_repo.set_plugin_state(tx, catalog_id, desired)
    if derr then return nil, nil, derr end
    local refreshed, rerr = catalog_repo.get(tx, catalog_id)
    return refreshed, job, rerr
end

return M
