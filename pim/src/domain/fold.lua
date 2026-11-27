-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local consts = require("consts")
local failure = require("failure")
local identity = require("identity")
local sections = require("sections")
local types = require("types")
local values = require("values")

local M = {}

type Step = { seq: integer, type: string, body: unknown }
type Counters = { products: integer, items: integer, trashed: integer }
type Change = { kind: string, attribute_id: integer?, ctx: string?, before: unknown, after: unknown, source: string? }
type HistoryStamp = { catalog_id: string, seq: integer, subject: string, actor: string, at: string, source: string?, origin: unknown }
type HistoryEntry = { stamp: HistoryStamp, changes: { Change } }
type ConfiguredBody = { plugin: string, config: types.JsonObject }
type RebuildBody = { plugin: string, checks: boolean?, checks_only: boolean?, check_revisions: { [string]: integer }? }
type CheckedEvent = { kind: "checked", seq: integer, type: string, body: types.CheckedBody }
type AssetBody = { asset_id: string, lease_until: string }
type ReapBody = { ids: { string } }
type ConfiguredEvent = { kind: "plugin_configured", seq: integer, type: string, body: ConfiguredBody }
type RebuildEvent = { kind: "plugin_rebuild", seq: integer, type: string, body: RebuildBody }
type SubmittedEvent = { kind: "proposal_submitted", seq: integer, type: string, body: types.ProposalSubmittedBody }
type DecidedEvent = { kind: "proposal_decided", seq: integer, type: string, body: types.ProposalDecidedBody }
type AssetEvent = { kind: "asset_reserved", seq: integer, type: string, body: AssetBody }
type ReapEvent = { kind: "assets_reaping", seq: integer, type: string, body: ReapBody }
type Event = types.FoldEvent | CheckedEvent | ConfiguredEvent | RebuildEvent | SubmittedEvent | DecidedEvent | AssetEvent | ReapEvent

M.ConfiguredEvent = ConfiguredEvent
M.RebuildEvent = RebuildEvent

local EV = consts.EVENTS
M.PRODUCT_EVENTS = {
    [EV.PRODUCT_CREATED] = true, [EV.PRODUCT_CHANGED] = true, [EV.PRODUCT_MOVED] = true,
    [EV.PRODUCT_DELETED] = true, [EV.PRODUCT_RESTORED] = true, [EV.PRODUCT_PURGED] = true,
}

-- FOLDED lists the event types the catalog projection folds.
M.FOLDED = {
    [EV.MODEL_RELEASE_REQUESTED] = true, [EV.SCHEMA_APPLIED] = true, [EV.TERM_CHANGED] = true, [EV.PRODUCT_RELEASED] = true, [EV.PRODUCT_WITHDRAWN] = true,
    [EV.PROPOSAL_SUBMITTED] = true, [EV.PROPOSAL_DECIDED] = true, [EV.ASSETS_REAPING] = true, [EV.ASSET_RESERVED] = true,
    [EV.PLUGIN_CONFIGURED] = true, [EV.PLUGIN_REBUILD] = true, [EV.PRODUCT_CHECKED] = true,
}
for t in pairs(M.PRODUCT_EVENTS) do M.FOLDED[t] = true end

-- typed reads a parsed step as PIM's fold event. The driver parsed the body
-- against the schema its type declares, which the body types in types.lua mirror.
function M.typed(step: Step): Event?
    local t, seq = step.type, step.seq
    if t == EV.MODEL_RELEASE_REQUESTED then return { kind = "model_release", seq = seq, type = t, body = step.body :: types.ModelReleaseBody } end
    if t == EV.SCHEMA_APPLIED then return { kind = "schema", seq = seq, type = t, body = step.body :: types.SchemaBody } end
    if t == EV.TERM_CHANGED then return { kind = "term", seq = seq, type = t, body = step.body :: types.TermBody } end
    if t == EV.PRODUCT_RELEASED then return { kind = "release", seq = seq, type = t, body = step.body :: types.ReleaseBody } end
    if t == EV.PRODUCT_WITHDRAWN then return { kind = "withdraw", seq = seq, type = t, body = step.body :: types.WithdrawBody } end
    if t == EV.PRODUCT_CHECKED then return { kind = "checked", seq = seq, type = t, body = step.body :: types.CheckedBody } end
    if t == EV.PRODUCT_CREATED then return { kind = "created", seq = seq, type = t, body = step.body :: types.ProductCreatedBody } end
    if t == EV.PLUGIN_CONFIGURED then return { kind = "plugin_configured", seq = seq, type = t, body = step.body :: ConfiguredBody } end
    if t == EV.PLUGIN_REBUILD then return { kind = "plugin_rebuild", seq = seq, type = t, body = step.body :: RebuildBody } end
    if t == EV.PROPOSAL_SUBMITTED then return { kind = "proposal_submitted", seq = seq, type = t, body = step.body :: types.ProposalSubmittedBody } end
    if t == EV.PROPOSAL_DECIDED then return { kind = "proposal_decided", seq = seq, type = t, body = step.body :: types.ProposalDecidedBody } end
    if t == EV.ASSET_RESERVED then return { kind = "asset_reserved", seq = seq, type = t, body = step.body :: AssetBody } end
    if t == EV.ASSETS_REAPING then return { kind = "assets_reaping", seq = seq, type = t, body = step.body :: ReapBody } end
    if M.PRODUCT_EVENTS[t] then return { kind = "product", seq = seq, type = t, body = step.body :: types.ProductBody } end
    return nil
end

-- count moves the catalog counters for a product's state change.
function M.count(batch: Counters, product: types.Product, from: string?, to: string)
    if from == to then return end
    local item = product.is_item == 1 and 1 or 0
    if from == "live" then batch.products = batch.products - 1; batch.items = batch.items - item end
    if from == "trashed" then batch.trashed = batch.trashed - 1 end
    if to == "live" then batch.products = batch.products + 1; batch.items = batch.items + item end
    if to == "trashed" then batch.trashed = batch.trashed + 1 end
end

-- history_rows lists the change rows an event contributes (spec 5.6): lifecycle,
-- schema and release rows always, value steps only when the event carries audit.
function M.history_rows(event: types.FoldEvent): (string, { Change })
    local rows: { Change } = {}
    if event.kind == "schema" then
        rows[1] = { kind = "schema", after = { generation = event.body.generation, class = event.body.class } }
        return "schema", rows
    elseif event.kind == "term" then
        local b = event.body
        rows[1] = { kind = "term", after = { labels = b.labels or {}, parent = b.parent, retired = b.retired == true } }
        return "t:" .. b.vocabulary .. ":" .. b.code, rows
    elseif event.kind == "release" then
        local b = event.body
        rows[1] = { kind = "released", after = { release_id = b.release_id, version = b.version, channels = b.channels or {} } }
        return "p:" .. b.product_id, rows
    elseif event.kind == "model_release" then
        rows[1] = { kind = "release_requested", after = { request_id = event.body.request_id, product_id = event.body.product_id } }
        return "p:" .. event.body.product_id, rows
    elseif event.kind == "withdraw" then
        rows[1] = { kind = "withdrawn", after = { channels = event.body.channels or {} } }
        return "p:" .. event.body.product_id, rows
    end
    local b = event.body
    local t = event.type
    if t == EV.PRODUCT_CREATED then
        rows[#rows + 1] = { kind = "created", after = { sku = b.sku, family = b.family, parent_id = b.parent_id, level = b.level, status = b.status } }
    elseif t == EV.PRODUCT_MOVED then
        rows[#rows + 1] = { kind = "moved", after = { parent_id = b.parent_id } }
    elseif t == EV.PRODUCT_DELETED then
        rows[#rows + 1] = { kind = "deleted" }
    elseif t == EV.PRODUCT_RESTORED then
        rows[#rows + 1] = { kind = "restored" }
    elseif t == EV.PRODUCT_PURGED then
        rows[#rows + 1] = { kind = "purged" }
    elseif b.status then
        rows[#rows + 1] = { kind = "status", before = b.previous_status, after = b.status }
    end
    if b.audit == true then
        for _, step in ipairs(b.patch or {}) do
            local kind = step.clear and "clear" or (step.unset and "unset" or "set")
            rows[#rows + 1] = { kind = kind, attribute_id = step.a, ctx = step.c, before = step.before, after = step.v, source = step.s }
        end
    end
    return "p:" .. b.product_id, rows
end

function M.history_entry(catalog_id: string, event: types.FoldEvent): (HistoryEntry?, error?)
    local subject, changes = M.history_rows(event)
    local actor, at = event.body.actor, event.body.at
    if not actor or not at then
        return nil, failure.corrupt("event " .. event.seq .. " carries no actor or command time")
    end
    local source: string? = nil
    local origin: types.JsonObject? = nil
    if event.kind == "product" or event.kind == "created" then
        source = event.body.source
        if event.body.origin or event.body.provenance or event.body.approval_item_id then
            origin = { origin = event.body.origin, provenance = event.body.provenance, approval_item_id = event.body.approval_item_id }
        end
    end
    return { stamp = { catalog_id = catalog_id, seq = event.seq, subject = subject, actor = actor, at = at, source = source,
        origin = origin }, changes = changes }, nil
end

function M.readiness_changed(before: types.Compiled, after: types.Compiled): { [string]: boolean }
    local previous, current = sections.readiness(before), sections.readiness(after)
    local changed: { [string]: boolean } = {}
    for id, rules in pairs(current) do
        changed[id] = values.canonical(rules) ~= values.canonical(previous[id])
    end
    return changed
end

function M.plugin_intents(catalog_id: string, previous: { [string]: types.PluginIntent }, plugins: { [string]: types.PluginEntry },
    generation: integer, seq: integer, configs: { [string]: types.JsonObject }?): ({ [string]: types.PluginIntent }?, error?)
    local desired: { [string]: types.PluginIntent } = {}
    for id, state in pairs(previous) do
        if plugins[id] then
            desired[id] = state
        else
            desired[id] = { active = false, seq = seq, generation = state.generation, lifecycle = { state = "pending" },
                attachment_id = state.attachment_id, removing = state.removing, config = state.config,
                projection_after = state.projection_after }
        end
    end
    for id in pairs(plugins) do
        local state = desired[id]
        if not state or not state.active then
            local aid, err = identity.attachment_id(catalog_id, id, generation)
            if err then return nil, err end
            local removing: { string } = {}
            if state then
                for _, pending in ipairs(state.removing or {}) do removing[#removing + 1] = pending end
                if state.attachment_id then removing[#removing + 1] = state.attachment_id end
            end
            desired[id] = { removing = removing, active = true, generation = generation, seq = seq, attachment_id = aid,
                config = (configs or {})[id] or {}, lifecycle = { state = "pending" } }
        end
    end
    return desired, nil
end

function M.plugin_configured(state: types.PluginIntent?, event: ConfiguredEvent | RebuildEvent): types.PluginIntent?
    if not state or not state.active or event.seq <= state.seq then return nil end
    if event.kind == "plugin_rebuild" then
        state.check_revisions = event.body.check_revisions or state.check_revisions
        if event.body.checks_only then return state end
    else
        state.config = event.body.config
    end
    state.seq = event.seq
    state.lifecycle = { state = "pending" }
    return state
end

return M
