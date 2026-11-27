-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local json = require("json")
local board = require("board")
local security = require("security")

local PLUGIN = "app:feed_contract_plugin"
local KIND = "app:feed_contract_state"
local M = {}

type WorkerInput = {
    thread_id: string, worker_input_mode: string, events: { unknown }?,
    projection: { id: string, kind: string, body: { worker_config: {
        plugin: string, attachment_id: string, config: { other_attachment: string? },
    } } },
    range: { to_seq: integer },
}

function M.project(input: WorkerInput): { [string]: unknown }
    local config = input.projection.body.worker_config
    local observed: { [string]: unknown } = {
        actor = assert(security.actor()):id(),
        mode = input.worker_input_mode,
        received_events = input.events ~= nil,
    }
    if input.worker_input_mode == "cursor_only" then
        local request = { board_id = input.thread_id, plugin = config.plugin, attachment_id = config.attachment_id,
            projection_id = input.projection.id, kind = input.projection.kind }
        local page, err = board.call("plugin_feed", request)
        observed.page = page
        observed.error = err and err:message()
        if config.config.other_attachment then
            request.attachment_id = config.config.other_attachment
            local foreign, denied = board.call("plugin_feed", request)
            observed.foreign = foreign
            observed.foreign_kind = denied and denied:kind()
            observed.foreign_code = denied and (denied:details() or {}).code
        end
    end
    return { patch = { observed = observed }, last_seq = input.range.to_seq }
end

local function activate(h: fixture.Handle, other_attachment: string?): string
    local applied = assert(h.call("apply_schema", {
        declaration = { plugins = { { use = PLUGIN } } },
        plugin_configs = { [PLUGIN] = other_attachment and { other_attachment = other_attachment } or {} },
    }))
    local context
    steps.wait_for("public feed projection registration", function(): boolean
        context = assert(h.call("plugin_context", { plugin = PLUGIN }))
        local projection = context.projections[KIND]
        return projection ~= nil and (projection.parked or projection.last_seq >= applied.seq)
    end)
    return assert(context.attachment_id) :: string
end

local function define()
    test.describe("Work plugin feed contract", function()
        test.it("serves an owned state page in a Core worker and refuses a foreign attachment", function()
            local member = scoped.member()
            local other = fixture.board({ actor = member.actor })
            local other_attachment = activate(other)
            local h = fixture.board({ actor = member.actor })
            local item = steps.create(h, "task")
            local attachment = activate(h, other_attachment)
            local observed
            for _, projection in ipairs(assert(h.call("plugin_projections", {})).projections) do
                if projection.kind == KIND then observed = assert(json.decode(projection.body)).observed end
            end
            assert(observed, "Core did not invoke the state worker")
            test.eq(observed.actor, member.id)
            test.eq(observed.mode, "cursor_only")
            test.is_false(observed.received_events)
            assert(observed.page, observed.error)
            test.eq(observed.page.attachment_id, attachment)
            test.eq(observed.page.changes[1].item_id, item)
            test.eq(observed.page.changes[1].life, "live")
            test.is_nil(observed.foreign)
            test.eq(observed.foreign_kind, errors.PERMISSION_DENIED)
            test.eq(observed.foreign_code, "plugin_projection_binding")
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
