-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Plans release and withdraw commands (spec 9). Release evaluates each item at
-- the command head from product rows, and releases a
-- self-contained snapshot to every channel the item is ready for.
local hash = require("hash")
local release_repo = require("release_repo")
local uuid = require("uuid")
local consts = require("consts")
local product_repo = require("product_repo")
local term_repo = require("term_repo")
local release_job_repo = require("release_job_repo")
local jobs = require("jobs")
local database = require("database")
local failure = require("failure")
local evaluate = require("evaluate")
local checks = require("checks")
local snapshot = require("snapshot")
local links = require("links")
local values = require("values")
local types = require("types")
local persist_types = require("persist_types")

local execution_identity = require("execution_identity")
local command_types = require("command_types")

local M = {}

local EV = consts.EVENTS

local function load(db: persist_types.Executor, catalog_id: string, ref: types.ProductRef?): (types.Product?, error?)
    if type(ref) ~= "table" then return nil, nil end
    local p: types.Product?
    local err: error?
    if type(ref.id) == "string" then p, err = product_repo.get(db, catalog_id, ref.id)
    elseif type(ref.sku) == "string" then p, err = product_repo.by_sku(db, catalog_id, ref.sku) end
    if err then return nil, err end
    if p and p.state ~= "live" then return nil, nil end
    return p, nil
end

local function terms(db: persist_types.Executor, catalog_id: string, refs: { [string]: boolean }): ({ [string]: { [string]: string } }?, error?)
    local out: { [string]: { [string]: string } } = {}
    for ref in pairs(refs) do
        local vocabulary, code = ref:match("^([^:]+):(.+)$")
        if vocabulary and code then
            local t, err = term_repo.get(db, catalog_id, vocabulary, code)
            if err then return nil, err end
            if t then out[ref] = t.labels end
        end
    end
    return out, nil
end

-- link_targets asks each link kind's owner to describe the ids a snapshot
-- carries, keyed kind:id; an id the owner no longer knows stays unlabelled.
-- Nothing is embedded when the snapshot carries no link.
local function link_targets(catalog: types.CatalogState, linked: { [string]: { [string]: boolean } }): ({ [string]: types.LinkTarget }?, error?)
    local kinds: { string } = {}
    for kind in pairs(linked) do kinds[#kinds + 1] = kind end
    if #kinds == 0 then return nil, nil end
    table.sort(kinds)
    local out: { [string]: types.LinkTarget } = {}
    for _, kind in ipairs(kinds) do
        local ids: { string } = {}
        for id in pairs(linked[kind]) do ids[#ids + 1] = id end
        table.sort(ids)
        local described, err = links.describe(kind, catalog.catalog_id, ids, (catalog.compiled.seam_owners or {})[kind])
        if err or not described then return nil, err end
        if kind == "asset" then
            for _, id in ipairs(ids) do
                if not described[id] then
                    return nil, errors.new({kind = errors.INVALID, message = "catalog asset is unavailable",
                        details = {code = "invalid_reference", asset_id = id}})
                end
            end
        end
        for id, target in pairs(described) do out[kind .. ":" .. id] = target end
    end
    return out, nil
end

-- unknown_channel names the first requested channel the schema lacks.
local function channel_problem(compiled: types.Compiled, channels: { unknown }?): types.Finding?
    for _, code in ipairs(channels or {}) do
        if type(code) ~= "string" then
            return { code = "invalid_channel", message = "channel codes must be strings" }
        end
        if not (compiled.channels or {})[code] then
            return { code = "unknown_channel", message = "unknown channel " .. code }
        end
    end
    return nil
end

local function active_request(catalog_id: string, model_id: string, version: integer): (persist_types.Reference?, error?)
    return database.with_tx("model release lookup", function(tx): (persist_types.Reference?, error?)
        local requests, err = release_job_repo.active(tx, catalog_id, model_id, version)
        if err or not requests then return nil, err end
        for _, request in ipairs(requests) do
            local job_id = request.job_id :: string
            local statuses, status_err = jobs.get_job_statuses_tx(tx, { job_id })
            if status_err then return nil, failure.coded(status_err, "internal") end
            local status = statuses and statuses[job_id]
            if status == "pending" or status == "running" then return request, nil end
        end
        return nil, nil
    end)
end

function M.release(db: persist_types.Executor, catalog: types.CatalogState, request: types.ReleaseRequest, deadline_ns: integer): (command_types.Planned?, error?)
    local compiled = catalog.compiled
    local outcomes: { types.Outcome } = {}
    local events: { types.Event } = {}
    local models: { [string]: persist_types.Reference } = {}
    local receipt_after_fold = false
    local published: { [string]: { [string]: { release_id: string, hash: string } } } = {}
    for index, item in ipairs(request.items) do
        local outcome: types.Outcome
        local expected = type(item.expect_version) == "number" and math.tointeger(item.expect_version) or nil
        local p, err = load(db, catalog.catalog_id, item.product)
        if err then return nil, err end
        local problem = channel_problem(compiled, item.channels)
        if problem then
            outcome = { outcome = "invalid", product_id = p and p.product_id or nil, findings = { problem } }
        elseif not p then
            outcome = { outcome = "invalid", findings = { { message = "product not found" } } }
        elseif p.status ~= "active" then
            outcome = { outcome = "invalid", product_id = p.product_id, findings = { { message = "only active products are released",
                code = "inactive" } } }
        elseif expected == nil then
            outcome = { outcome = "conflict", product_id = p.product_id, version = p.version,
                findings = { { code = "invalid_version", message = "expect_version must be an integer" } } }
        elseif expected ~= p.version then
            outcome = { outcome = "conflict", product_id = p.product_id, version = p.version,
                findings = { { code = "version_conflict", message = "product changed" } } }
        elseif p.is_item ~= 1 then
            local model_key = p.product_id .. ":" .. p.version
            local job = models[model_key]
            if not job then
                local jerr: error?
                job, jerr = active_request(catalog.catalog_id, p.product_id, p.version)
                if jerr then return nil, jerr end
                if not job then
                    local identity, ierr = execution_identity.capture()
                    if ierr or not identity then return nil, ierr :: error? end
                    local request_id = uuid.v7() :: string
                    events[#events + 1] = { type = EV.MODEL_RELEASE_REQUESTED, subject = "model-release:" .. p.product_id,
                        body = { request_id = request_id, product_id = p.product_id, version = p.version, root = p.level == 0,
                            identity = identity :: types.JsonObject, channels = item.channels } }
                    job = { request_id = request_id }
                    receipt_after_fold = true
                end
                models[model_key] = job :: persist_types.Reference
            end
            local reference = job :: persist_types.Reference
            outcome = { outcome = "queued", product_id = p.product_id, version = p.version,
                request_id = reference.request_id, job_id = reference.job_id }
        else
            local lineage, lerr = product_repo.lineage(db, catalog.catalog_id, p)
            if lerr or not lineage then return nil, lerr end
            local view_wide, check_err = evaluate.checks(compiled, p, lineage, checks.run, "release", deadline_ns)
            if check_err or not view_wide then return nil, check_err end
            local ready: { string } = {}
            local blocked: { types.Finding } = {}
            local names: { string } = {}
            for id in pairs(compiled.channels or {}) do names[#names + 1] = id end
            table.sort(names)
            for _, id in ipairs(names) do
                local wanted = item.channels == nil
                for _, c in ipairs(item.channels or {}) do if c == id then wanted = true end end
                if wanted then
                    local findings, channel_err = evaluate.channel(compiled, p, lineage, compiled.channels[id] :: types.Channel, view_wide)
                    if channel_err then return nil, channel_err end
                    if findings and #findings == 0 then ready[#ready + 1] = id
                    elseif findings then
                        for _, f in ipairs(findings) do
                            f.channel = id
                            blocked[#blocked + 1] = f
                        end
                    end
                end
            end
            if #ready == 0 then
                outcome = { outcome = "not_ready", product_id = p.product_id, version = p.version, findings = blocked }
            else
                local snap, refs, linked, snap_err = snapshot.build(compiled, p, lineage)
                if not snap or not refs or not linked then return nil, snap_err end
                local labels, terr = terms(db, catalog.catalog_id, refs)
                if terr or not labels then return nil, terr end
                snap.terms = labels
                local described, lerr = link_targets(catalog, linked)
                if lerr then return nil, lerr end
                snap.links = described
                local text = values.canonical(snap)
                if #text > types.LIMITS.snapshot_bytes then
                    outcome = { outcome = "invalid", product_id = p.product_id, findings = { { message = "release snapshot exceeds 512 KB" } } }
                else
                    local digest = tostring(hash.sha256(text))
                    local current = published[p.product_id]
                    if not current then
                        local publications, perr = release_repo.published(db, catalog.catalog_id, p.product_id)
                        if perr or not publications then return nil, perr end
                        current = publications
                        published[p.product_id] = current
                    end
                    local existing: string? = nil
                    for _, channel in ipairs(ready) do
                        local pub = current[channel]
                        if not pub or pub.hash ~= digest then
                            existing = nil
                            break
                        end
                        existing = existing or pub.release_id
                    end
                    local release_id = existing or uuid.v7() :: string
                    if not existing then
                        events[#events + 1] = { type = EV.PRODUCT_RELEASED, subject = "r:" .. p.product_id,
                            body = { product_id = p.product_id, release_id = release_id, version = p.version,
                                generation = catalog.generation, snapshot = snap, hash = digest, channels = ready } }
                        for _, channel in ipairs(ready) do
                            current[channel] = { release_id = release_id, hash = digest }
                        end
                    end
                    outcome = { outcome = existing and "unchanged" or "released", product_id = p.product_id, version = p.version,
                        findings = #blocked > 0 and blocked or nil }
                    outcome.release_id = release_id
                    outcome.hash = digest
                    outcome.channels = ready
                end
            end
        end
        outcome.index = index
        outcomes[index] = outcome
    end
    return { outcomes = outcomes, events = events, receipt_after_fold = receipt_after_fold }, nil
end

function M.withdraw(db: persist_types.Executor, catalog: types.CatalogState, request: types.ReleaseRequest): (command_types.Planned?, error?)
    local outcomes: { types.Outcome } = {}
    local events: { types.Event } = {}
    local publications: { [string]: { persist_types.Publication } } = {}
    for index, item in ipairs(request.items) do
        local outcome: types.Outcome
        local p, err = load(db, catalog.catalog_id, item.product)
        if err then return nil, err end
        local problem = channel_problem(catalog.compiled, item.channels)
        if problem then
            outcome = { outcome = "invalid", product_id = p and p.product_id or nil, findings = { problem } }
        elseif not p then
            outcome = { outcome = "invalid", findings = { { message = "product not found" } } }
        else
            local rows = publications[p.product_id]
            if not rows then
                local loaded, derr = release_repo.publications(db, catalog.catalog_id, p.product_id)
                if derr or not loaded then return nil, derr end
                rows = loaded
                publications[p.product_id] = rows
            end
            local channels: { string } = {}
            for _, d in ipairs(rows) do
                local wanted = item.channels == nil
                for _, c in ipairs(item.channels or {}) do if c == d.channel then wanted = true end end
                if wanted and d.state == "published" then
                    channels[#channels + 1] = d.channel
                    d.state = "withdrawn"
                end
            end
            if #channels == 0 then
                outcome = { outcome = "unchanged", product_id = p.product_id }
            else
                events[#events + 1] = { type = EV.PRODUCT_WITHDRAWN, subject = "r:" .. p.product_id,
                    body = { product_id = p.product_id, channels = channels } }
                outcome = { outcome = "withdrawn", product_id = p.product_id }
                outcome.channels = channels
            end
        end
        outcome.index = index
        outcomes[index] = outcome
    end
    return { outcomes = outcomes, events = events }, nil
end

return M
