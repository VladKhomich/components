-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local budget = require("budget")
local catalog_repo = require("catalog_repo")
local checks = require("checks")
local clock = require("clock")
local component = require("component")
local consts = require("consts")
local database = require("database")
local defaults = require("defaults")
local evaluate = require("evaluate")
local execution_identity = require("execution_identity")
local failure = require("failure")
local item_index = require("item_index")
local jobs = require("jobs")
local job_types = require("job_types")
local json = require("json")
local product_repo = require("product_repo")
local persist_types = require("persist_types")
local read_threads = require("read_threads")
local threads = require("threads")
local types = require("types")
local writer = require("writer")

local M = {}
local OWNER = "kickside.pim.jobs:checks"
local BATCH = "kickside.pim.jobs:checks_batch"
local ROWS = 16

type Input = job_types.Input<{ catalog_id: string? }>
type BatchInput = { catalog_id: string, deadline: string? }
type Progress = { continue: boolean, deadline_ms: integer? }
type RunResult = job_types.SelfCompleted | { checked: boolean }
type Entry = { item: types.Product, lineage: types.Lineage }

-- Mark one family page pending and advance the rescan in the same transaction.
local function rescan(catalog_id: string): (boolean?, error?)
    return database.with_tx("checks rescan", function(tx, dialect): (boolean?, error?)
        local catalog, err = catalog_repo.get(tx, catalog_id, dialect)
        if err or not catalog then return nil, err or failure.catalog_not_initialized() end
        local after = catalog.checks_rescan_after
        if after == nil then return false, nil end
        local family_after, product_after = "", ""
        if after ~= "" then
            local parsed, decode_err = json.decode(after)
            local cursor = parsed :: { unknown }?
            if decode_err or type(cursor) ~= "table" or type(cursor[1]) ~= "string" or type(cursor[2]) ~= "string" then
                return nil, failure.corrupt("checks rescan cursor is malformed")
            end
            family_after, product_after = cursor[1] :: string, cursor[2] :: string
        end
        local family: string? = nil
        for code, rules in pairs(catalog.compiled.families) do
            if code >= family_after and (not family or code < family) and evaluate.has_interactive(rules) then family = code end
        end
        if not family then
            local _, cursor_err = catalog_repo.set_checks_rescan(tx, catalog_id, nil)
            return false, cursor_err
        end
        local ids, page_err = product_repo.page_by_family(tx, catalog_id, family, family == family_after and product_after or "", ROWS)
        if page_err or not ids then return nil, page_err end
        local _, due_err = product_repo.mark_due(tx, catalog_id, ids, catalog.applied_seq)
        if due_err then return nil, due_err end
        local dirty: { [string]: boolean } = {}
        for _, id in ipairs(ids) do dirty[id] = true end
        local index_err = item_index.recompute(tx, dialect, catalog, dirty)
        if index_err then return nil, index_err end

        local next_cursor: string?
        if #ids == ROWS then
            next_cursor = json.encode({ family, ids[#ids] })
        else
            local next_family: string? = nil
            for code, rules in pairs(catalog.compiled.families) do
                if code > family and (not next_family or code < next_family) and evaluate.has_interactive(rules) then next_family = code end
            end
            if next_family then next_cursor = json.encode({ next_family, "" }) end
        end
        local _, cursor_err = catalog_repo.set_checks_rescan(tx, catalog_id, next_cursor)
        if cursor_err then return nil, cursor_err end
        return next_cursor ~= nil, nil
    end)
end

local function load(tx: persist_types.Executor, current: types.Catalog): ({ Entry }?, error?)
    local products, read_err = product_repo.check_due(tx, current.catalog_id, { seq = 0, product_id = "" }, ROWS)
    if read_err or not products then return nil, read_err end
    local entries: { Entry } = {}
    local cache: { [string]: types.Product } = {}
    for _, item in ipairs(products) do
        local lineage, err = product_repo.lineage(tx, current.catalog_id, item, cache)
        if err or not lineage then return nil, err end
        entries[#entries + 1] = { item = item, lineage = lineage }
    end
    return entries, nil
end

function M.batch(input: BatchInput): (Progress?, error?)
    local catalog_id = input.catalog_id
    local _, access_err = component.validate_access(catalog_id, component.ACCESS.WRITE)
    if access_err then return nil, failure.coded(access_err, "catalog_access_denied") end
    local deadline, deadline_err = budget.deadline(input.deadline)
    if deadline_err or not deadline then return nil, deadline_err end
    local client, open_err = threads.open()
    if open_err or not client then return nil, open_err end
    local head, head_err = read_threads.find(client, catalog_id)
    if head_err or not head then return nil, head_err or failure.catalog_not_initialized() end
    local caught, catch_err = threads.catch_up(client, catalog_id, consts.PROJECTION_KIND, deadline, head.event_count)
    if catch_err then return nil, failure.coded(catch_err, "projection_behind") end
    if not caught or not caught.done then return { continue = true }, nil end
    local entries, catalog, load_err = database.with_snapshot(catalog_id, load)
    if load_err or not entries or not catalog then return nil, load_err end
    local expected = math.max(catalog.applied_seq, caught.last_seq or 0)
    for _, entry in ipairs(entries) do
        if not budget.enough(deadline, 1000) then return { continue = true }, nil end
        local stamp = checks.interactive(catalog, entry.item, entry.lineage)
        local seq, stamp_err = checks.stamp(writer.system, catalog_id, { product_id = entry.item.product_id,
            version = entry.item.version, generation = stamp.generation, findings = stamp.findings }, expected, deadline)
        if stamp_err then return nil, stamp_err end
        if not seq then return { continue = true }, nil end
        expected = seq
    end
    if catalog.checks_rescan_after ~= nil and #entries < ROWS then
        local _, rescan_err = rescan(catalog_id)
        if rescan_err then return nil, rescan_err end
        return { continue = true }, nil
    end
    return { continue = #entries == ROWS }, nil
end

local function work(job: job_types.Job, catalog_id: string, deadline: clock.Deadline, operating: types.Policy): (RunResult?, error?)
    local context, context_err = component.get_private_context(catalog_id)
    if context_err then return nil, failure.coded(context_err, "catalog_identity_unavailable") end
    local identity = context and (context :: types.JsonObject)[execution_identity.CONTEXT_KEY]
    if identity == nil then return nil, failure.corrupt("catalog holds no execution identity", "catalog_identity_absent") end
    for _ = 1, operating.job_batches do
        if not budget.enough(deadline, operating.command_deadline_ms) then break end
        local valid, lease_err = jobs.lease_valid(job.id, budget.lease(job))
        if lease_err then return nil, failure.coded(lease_err, "checks_lease_failed") end
        if not valid then return { self_completed = true }, nil end
        local out, err = execution_identity.run_as(identity, BATCH, { catalog_id = catalog_id, deadline = job.deadline },
            { deferred_owner = OWNER, execution_root = catalog_id })
        if err then return nil, err :: error end
        if not (out :: Progress).continue then return { checked = true }, nil end
    end
    local completion, err = jobs.complete(job.id, budget.lease(job), { rearm = clock.now() })
    if err then return nil, failure.coded(err, "checks_rearm_failed") end
    return { self_completed = true, completion = completion :: job_types.Completion? }, nil
end

function M.run(input: Input): (RunResult?, error?)
    local job = input.job
    local catalog_id = input.payload and input.payload.catalog_id
    if not job or type(catalog_id) ~= "string" then
        return nil, errors.new({ kind = errors.INVALID, message = "checks job is malformed", details = { code = "checks_job_invalid" } })
    end
    local operating, err = database.with_db(function(ex)
        return defaults.catalog_policy(ex, catalog_id)
    end)
    if err or not operating then return nil, err end
    local deadline, deadline_err = budget.deadline(job.deadline)
    if deadline_err or not deadline then return nil, deadline_err end
    return work(job, catalog_id, deadline, operating)
end

return M
