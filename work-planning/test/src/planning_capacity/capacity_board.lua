-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Planning capacity boards: a Planning-enabled board, capacity rows and the capacity projection catch-up.
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")

local M = {}

M.PLUGIN = "kickside.work.planning:plugin"
M.PACK = "kickside.work.planning:pack"
local PROJECTION = "kickside.work.planning:capacity_lifecycle"

function M.report(caller, method, input)
    return caller.call("contract_request", {
        contract = "kickside.work.planning:planning", method = method, value = input,
    })
end

function M.board(caller)
    local h = scoped.board(caller, {
        key_prefix = fixture.fresh_prefix(),
        fields = {
            { code = "title", form = "text" },
            { code = "assignee", type = "principal", index = "key" },
            { code = "estimate", form = "int", index = "number" },
            { code = "visibility_level", form = "text", index = "key" },
        },
        item_types = {
            { id = "task", process = "delivery", fields = { "title", "assignee", "estimate", "visibility_level" } },
        },
        processes = { { id = "delivery", initial = "open", states = {
            { id = "open", category = "started" }, { id = "done", category = "completed" },
            { id = "canceled", category = "canceled" },
        }, transitions = {
            { id = "finish", from = { "open" }, to = "done" }, { id = "cancel", from = { "open" }, to = "canceled" },
        } } },
        visibility = { field = "visibility_level", bypass = "admin", levels = { { id = "private", holders = {} } } },
    })
    local started = steps.call(h, "pack_apply", { pack = M.PACK, expected_generation = 1, key = "planning",
        plugin_configs = { [M.PLUGIN] = { issue_types = { "task" }, points_field = "estimate" } } })
    steps.wait_for_job(started.job_id :: string, true)
    return h
end

function M.capacity(h, sprint, unit, rows)
    local state = steps.ready(h)
    local result, err = M.report(h.executor, "set_capacity", {
        board_id = h.id, sprint_id = sprint, expected_version = 0, unit = unit,
        rows = rows or { { person = h.executor.id, amount = 8 }, { person = scoped.member().id, amount = 0 } },
    })
    assert(result, steps.detail(err))
    test.eq(result.version, 1)
    return assert(state.attachment_id)
end

function M.caught_up(h): integer
    local target = steps.ready(h).as_of
    local listed = steps.call(h, "contract_request", {
        contract = "kickside.core:threads", method = "list_projections", value = { thread_id = h.id },
    })
    local key
    for _, projection in ipairs(listed.projections) do
        if projection.kind == PROJECTION then key = projection.projection_key end
    end
    local result = steps.call(h, "contract_request", {
        contract = "kickside.core:threads", method = "catch_up_projection",
        value = { thread_id = h.id, kind = PROJECTION, projection_key = assert(key), target_seq = target, max_ticks = 40 },
    })
    test.is_true(result.done)
    local cursor = steps.ready(h).projections[PROJECTION]
    test.is_false(cursor.bootstrapping)
    test.is_true(cursor.last_seq >= target)
    return result.ticks
end

return M
