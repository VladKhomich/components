-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog_repo = require("catalog_repo")
local clock = require("clock")
local component = require("component")
local consts = require("consts")
local database = require("database")
local defaults = require("defaults")
local domain_items = require("domain_items")
local failure = require("failure")
local logger = require("logger"):named("kickside.pim.command.writer")
local persist_types = require("persist_types")
local pipeline = require("pipeline")
local plugin_lifecycle = require("plugin_lifecycle")
local policy = require("policy")
local receipt_repo = require("receipt_repo")
local security = require("security")
local threads = require("threads")
local types = require("types")

local M = {}

type Build = (persist_types.Executor, types.CatalogState, integer, types.Policy, integer) -> (types.Plan?, error?)

function M.reconcile_plugins(catalog_id: string, current: types.CatalogState?)
    local err: error?
    if not current then
        current, err = database.with_db(function(db) return catalog_repo.get(db, catalog_id) end)
    end
    if current then err = plugin_lifecycle.stale(current) end
    if err then logger:warn("plugin reconcile demand failed", { catalog_id = catalog_id, error = tostring(err) }) end
end

function M.require_access(catalog_id: string, access: integer): error?
    if not security.actor() then return errors.new({ details = { code = "authentication_required" }, kind = errors.PERMISSION_DENIED, message = "an authenticated actor is required" }) end
    if catalog_id == "" then return failure.invalid("catalog_id required") end
    local _, err = component.validate_access(catalog_id, access)
    if err then return failure.coded(errors.wrap(err, "catalog access denied"), "catalog_access_denied") end
    return nil
end

-- actor_id names the caller; require_access has already admitted it.
function M.actor_id(): string
    return (security.actor() :: security.Actor):id()
end

-- run executes one command through the command pipeline under the
-- head guard, giving the planner the catalog, thread head and deployment policy.
function M.run(catalog_id: string, idempotency: types.Idempotency?, fingerprint: unknown, trace_context: types.TraceContext?,
    build: Build, deadline: clock.Deadline?, source: string?, lifecycle_batch: boolean?): (types.CommandResult?, error?)
    local base, oerr = defaults.read()
    if oerr or not base then return nil, oerr end
    local current, rerr = database.with_db(function(db)
        return catalog_repo.get(db, catalog_id)
    end)
    if rerr then return nil, rerr end
    if not current then return nil, failure.catalog_not_initialized() end
    if not lifecycle_batch then M.reconcile_plugins(catalog_id, current) end
    local operating = policy.effective(base, current.compiled.policy)
    local c, cerr = threads.open()
    if not c then return nil, cerr end
    local actor = M.actor_id()
    local function save_receipt(marker: string, hashed: string, position: pipeline.ReceiptPosition, at: string,
        result: types.JsonObject?): (boolean?, error?)
        local days, days_err = database.receipt_days()
        if days_err or not days then return nil, days_err end
        return database.with_tx("command key reservation", function(tx, dialect)
            if result then return receipt_repo.noop(tx, catalog_id, marker, hashed, result, position, at, days, dialect) end
            return receipt_repo.reserve(tx, catalog_id, marker, hashed, position, at, days, dialect)
        end)
    end
    local out, err = pipeline.run({
        client = c, actor = actor, deadline_ms = operating.command_deadline_ms, deadline = deadline, fingerprint = fingerprint,
            trace_context = trace_context, idempotency = idempotency,
        -- A sourced replay checks permission through the sampled catalog head.
        receipt_requires_head = source ~= nil,
        receipt = function(marker: string): (types.Receipt?, integer?, error?)
            if source then
                local catalog, err = database.with_db(function(db: persist_types.Executor) return catalog_repo.get(db, catalog_id) end)
                if err then return nil, nil, err end
                if not catalog then return nil, nil, failure.catalog_not_initialized() end
                local _, access_err = domain_items.authorize_source(catalog, source, actor)
                if access_err then return nil, nil, access_err end
            end
            local stored, err = database.with_db(function(ex) return receipt_repo.get(ex, catalog_id, marker) end)
            if err or not stored then return nil, nil, err end
            return stored.receipt, stored.first_seq, nil
        end,
        reserve = function(marker: string, hashed: string, position: pipeline.ReceiptPosition, at: string)
            return save_receipt(marker, hashed, position, at, nil)
        end,
        noop = function(marker: string, hashed: string, result: types.JsonObject, position: pipeline.ReceiptPosition, at: string)
            return save_receipt(marker, hashed, position, at, result)
        end,
        thread = { id = catalog_id, kind = consts.PROJECTION_KIND, source = consts.EXTERNAL_SOURCE },
        build = function(last_seq: integer, until_at: clock.Deadline): (pipeline.Attempt?, error?)
            return database.with_db(function(db): (pipeline.Attempt?, error?)
                local catalog, rerr = catalog_repo.get(db, catalog_id)
                if rerr then return nil, rerr end
                if not catalog then return nil, failure.catalog_not_initialized() end
                local head=math.max(catalog.applied_seq,last_seq)
                local plan,berr=build(db,catalog,head,base,until_at.ns)
                if berr or not plan then return nil,berr end
                return { result = plan.result :: types.JsonObject, events = plan.events, expect = { head = head },
                    as_of = head, catalog_seq = catalog.applied_seq, receipt_after_fold = plan.receipt_after_fold }, nil
            end)
        end,
    })
    if err or not out then return nil, err end
    return out :: types.CommandResult, nil
end

function M.system(catalog_id: string, events: { types.Event }, expect: types.ThreadExpect,
    deadline: clock.Deadline?): (integer?, error?)
    if deadline then
        local access_err = M.require_access(catalog_id, component.ACCESS.WRITE)
        if access_err then return nil, access_err end
    else
        -- Core admits scoped retention publications and schedules their fold.
        local actor = security.actor()
        if not actor or actor:id() ~= "system:kickside.pim.retention" then
            return nil, errors.new({ kind = errors.PERMISSION_DENIED,
                message = "retention publication requires the retention owner", details = { code = "retention_access_denied" } })
        end
        for _, event in ipairs(events) do
            if not security.can("threads.output.publish", event.type) then
                return nil, errors.new({ kind = errors.PERMISSION_DENIED,
                    message = "retention publication is outside the owner scope", details = { code = "retention_access_denied" } })
            end
        end
    end
    local client, open_err = threads.open()
    if open_err or not client then return nil, open_err end
    local seq, err = threads.append(client, catalog_id, events, expect)
    if err then return nil, failure.coded(err, "append_failed") end
    if not deadline or not seq then return seq, nil end
    local caught, catch_err = threads.catch_up(client, catalog_id, consts.PROJECTION_KIND, deadline, seq)
    if catch_err then return nil, failure.coded(catch_err, "projection_behind") end
    if not caught or not caught.done then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, details = { code = "projection_behind" },
            message = "the projection did not reach the system event" })
    end
    return seq, nil
end

-- Only the registration winner can append the prepared first schema.
function M.commit_initial_schema(client: types.ThreadsClient, catalog_id: string, plan: types.Plan): error?
    local access_err = M.require_access(catalog_id, component.ACCESS.ADMIN)
    if access_err then return access_err end
    local operating, err = defaults.read()
    if err or not operating then return err end
    local _, commit_err = pipeline.run({
        client = client, actor = M.actor_id(), deadline_ms = operating.command_deadline_ms,
        thread = { id = catalog_id, kind = consts.PROJECTION_KIND, source = consts.EXTERNAL_SOURCE },
        build = function(head: integer): (pipeline.Attempt?, error?)
            if head ~= 0 then return nil, failure.catalog_not_initialized() end
            return { result = plan.result :: types.JsonObject, events = plan.events, expect = { head = 0 }, as_of = 0, catalog_seq = 0 }, nil
        end,
    })
    return commit_err
end

return M
