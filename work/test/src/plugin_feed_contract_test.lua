-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local json = require("json")
local board = require("board")
local work = require("work")
local contract = require("contract")
local ctx = require("ctx")
local security = require("security")
local time = require("time")

local PLUGIN = "app:feed_contract_plugin"
local KIND = "app:feed_contract_state"
local EVENT_KIND = "app:feed_contract_events"
local FRAME = "app:projection_frame"
local M = {}

type WorkerInput = {
    thread_id: string, worker_input_mode: string, events: { unknown }?,
    projection: { id: string, kind: string, body: { worker_config: {
        plugin: string, attachment_id: string, config: { other_attachment: string?, target: work.PluginFeedRequest? },
    } } },
    range: { to_seq: integer },
}

function M.inspect(request: { [string]: unknown }): { [string]: unknown }
    local actor = assert(security.actor())
    local policies: { string } = {}
    for _, policy in ipairs(assert(security.scope()):policies()) do
        policies[#policies + 1] = policy:id()
    end
    table.sort(policies)
    return { actor = actor:id(), actor_meta = actor:meta(), policies = policies, context = ctx.all(), request = request }
end

function M.project(input: WorkerInput): { [string]: unknown }
    local config = input.projection.body.worker_config
    local observed: { [string]: unknown } = {
        actor = assert(security.actor()):id(),
        mode = input.worker_input_mode,
        received_events = input.events ~= nil,
        work_store_access = security.can("registry.get", "kickside.work.persist:board_repo"),
    }
    local handle, open_err
    if input.worker_input_mode == "cursor_only" or config.config.target then
        handle, open_err = board.board()
    end
    if input.worker_input_mode == "cursor_only" then
        local request = { board_id = input.thread_id, plugin = config.plugin, attachment_id = config.attachment_id,
            projection_id = input.projection.id, kind = input.projection.kind }
        local page, err = nil, open_err
        if handle then page, err = handle:plugin_feed(request) end
        observed.page = page
        observed.error = err and err:message()
        if config.config.other_attachment then
            request.attachment_id = config.config.other_attachment
            local foreign, denied = nil, open_err
            if handle then foreign, denied = handle:plugin_feed(request) end
            observed.foreign = foreign
            observed.foreign_kind = denied and denied:kind()
            observed.foreign_code = denied and (denied:details() or {}).code
        end
    end
    if config.config.target then
        local page, denied = nil, open_err
        if handle then page, denied = handle:plugin_feed(config.config.target) end
        observed.target_feed = page ~= nil
        observed.target_code = denied and (denied:details() or {}).code
        local definition, err = contract.get(FRAME)
        if definition then
            local client
            client, err = definition:with_actor(security.actor()):with_scope(security.scope()):open()
            if client then observed.frame, err = client:inspect(config.config.target) end
        end
        observed.frame_error = err and err:message()
    end
    return { patch = { observed = observed }, last_seq = input.range.to_seq }
end

local function covered(h: fixture.Handle, state_seq: integer, event_seq: integer): (string, integer)
    local deadline = time.now():utc():add(60 * time.SECOND)
    steps.plugins_settled(h)
    local registration = steps.call(h, "plugin_context", { plugin = PLUGIN })
    test.eq(registration.lifecycle.state, "ready", assert(json.encode(registration.lifecycle)))
    test.not_nil(registration.projections[KIND])
    test.not_nil(registration.projections[EVENT_KIND])
    local ticks = 0
    local targets = { [KIND] = state_seq, [EVENT_KIND] = event_seq }
    for kind, seq in pairs(targets) do
        local caught = steps.call(h, "contract_request", {
            contract = "kickside.core:threads", method = "catch_up_projection",
            value = { thread_id = h.id, kind = kind, projection_key = "kickside.work.plugin:" .. PLUGIN,
                target_seq = seq, deadline = deadline:format("2006-01-02T15:04:05.000000000Z") },
        })
        test.is_true(caught.done)
        ticks = ticks + (caught.ticks :: integer)
    end
    local context = steps.call(h, "plugin_context", { plugin = PLUGIN })
    for kind, seq in pairs(targets) do
        local cursor = context.projections[kind]
        test.is_true(not cursor.parked and cursor.last_seq >= seq)
    end
    return assert(context.attachment_id) :: string, ticks
end

local function activate(h: fixture.Handle, config: { [string]: unknown }?): string
    local applied = steps.call(h, "apply_schema", {
        declaration = { plugins = { { use = PLUGIN } } },
        plugin_configs = { [PLUGIN] = config or {} },
    })
    local created = steps.create(h, "task")
    local seq = assert(steps.get(h, created)).item.updated_seq :: integer
    local attachment = covered(h, applied.seq :: integer, seq)
    return attachment
end

local function projection(h: fixture.Handle, kind: string): (string, { [string]: unknown })
    for _, entry in ipairs(assert(h.call("plugin_projections", {})).projections) do
        if entry.kind == kind then return entry.id, assert(json.decode(entry.body)) end
    end
    error("Core did not register " .. kind)
end

local function same(left: unknown, right: unknown): boolean
    if type(left) ~= "table" or type(right) ~= "table" then return left == right end
    local a, b = left :: { [unknown]: unknown }, right :: { [unknown]: unknown }
    for key, value in pairs(a) do
        if not same(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function define()
    local extension_case = fixture.bare_profile() and test.it_skip or test.it
    test.describe("Work plugin feed contract", function()
        extension_case("serves an owned state page in a Core worker and refuses a foreign attachment", function()
            local member = scoped.member()
            local other = fixture.board({ actor = member.actor })
            local other_attachment = activate(other)
            local h = fixture.board({ actor = member.actor })
            local item = steps.create(h, "task")
            local attachment = activate(h, { other_attachment = other_attachment })
            local cursors = steps.call(h, "plugin_context", { plugin = PLUGIN }).projections
            local committed, ticks = covered(h, cursors[KIND].last_seq :: integer, cursors[EVENT_KIND].last_seq :: integer)
            test.eq(committed, attachment)
            test.eq(ticks, 0)
            local _, body = projection(h, KIND)
            local observed = body.observed
            assert(observed, "Core did not invoke the state worker")
            test.eq(observed.actor, member.id)
            test.eq(observed.mode, "cursor_only")
            test.is_false(observed.received_events)
            test.is_false(observed.work_store_access)
            assert(observed.page, observed.error)
            test.eq(observed.page.attachment_id, attachment)
            test.eq(observed.page.changes[1].item_id, item)
            test.eq(observed.page.changes[1].life, "live")
            test.is_nil(observed.foreign)
            test.eq(observed.foreign_kind, errors.PERMISSION_DENIED)
            test.eq(observed.foreign_code, "plugin_projection_binding")
        end)

        extension_case("carries distinct attachment authority for identical contract requests", function()
            local member = scoped.member()
            local owner, other = fixture.board({ actor = member.actor }), fixture.board({ actor = member.actor })
            local attachment = activate(owner)
            local id = projection(owner, KIND)
            local target = { board_id = owner.id, plugin = PLUGIN, attachment_id = attachment, projection_id = id, kind = KIND }
            activate(owner, { target = target })
            activate(other, { target = target })
            local owner_id, owned = projection(owner, KIND)
            local other_id, foreign = projection(other, KIND)
            test.eq(owner_id, id)
            test.is_true(owner_id ~= other_id)
            local own_frame = assert(owned.observed.frame, owned.observed.frame_error)
            local foreign_frame = assert(foreign.observed.frame, foreign.observed.frame_error)
            local _, events = projection(other, EVENT_KIND)
            test.eq(events.observed.mode, "prefetch_events")
            test.is_true(events.observed.received_events)
            test.eq(assert(events.observed.frame, events.observed.frame_error).actor, member.id)
            test.is_true(same(own_frame.request, target))
            test.is_true(same(foreign_frame.request, target))
            test.eq(own_frame.actor, member.id)
            test.eq(foreign_frame.actor, member.id)
            test.eq(own_frame.actor_meta.component_id, owner.id)
            test.eq(foreign_frame.actor_meta.component_id, other.id)
            local distinct = false
            for _, field in ipairs({ "actor_meta", "policies", "context" }) do
                distinct = distinct or not same(own_frame[field], foreign_frame[field])
            end
            test.is_true(distinct, "identical receiver authority: " .. assert(json.encode(own_frame)))
            test.is_true(owned.observed.target_feed)
            test.eq(foreign.observed.target_code, "plugin_projection_binding")
            local _, own_events = projection(owner, EVENT_KIND)
            test.eq(own_events.observed.target_code, "plugin_projection_binding")
        end)

        test.it("reads the committed append head through the public Threads contract", function()
            local h = fixture.board()
            local first = assert(h.call("plugin_projections", {})).event_count
            local item = steps.create(h, "task")
            local created = assert(steps.get(h, item)).item.updated_seq
            test.is_true(created > first)
            test.eq(assert(h.call("plugin_projections", {})).event_count, created)
            test.eq(steps.one(h, { op = "set", item = item, values = { title = "next" } }).status, "applied")
            local edited = assert(steps.get(h, item)).item.updated_seq
            test.is_true(edited > created)
            test.eq(assert(h.call("plugin_projections", {})).event_count, edited)
        end)
    end)
end

M.run = test.run_cases(define)
return M
