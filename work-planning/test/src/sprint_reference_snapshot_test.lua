-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local function subject()
    local admin = scoped.admin()
    local board = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "kickside.work.planning:pack")
    steps.ready(board)
    local sprint = steps.create(board, "sprint", { planning_name = "Period", planning_start = "2026-11-01", planning_end = "2026-11-14" })
    return admin, board, sprint
end

return { run = test.run_cases(function()
    test.describe("Planning sprint reference snapshots", function()
        test.it("resolves membership against the committed sprint dates", function()
            local admin, board, sprint = subject()
            local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint } })
            local executor = funcs.new():with_actor(admin.actor):with_scope(admin.scope)
            local request = { board_id = board.id, item = item, work_date = "2026-11-10" }
            test.eq(assert(executor:call("app:planning_capability", { method = "resolve", request = request })).sprint_id, sprint)
            test.eq(steps.one(board, { op = "set", item = sprint, values = { planning_end = "2026-11-05" } }).status, "applied")
            test.is_nil(assert(executor:call("app:planning_capability", { method = "resolve", request = request })).sprint_id)
            request.work_date = "2026-11-05"
            test.eq(assert(executor:call("app:planning_capability", { method = "resolve", request = request })).sprint_id, sprint)
        end)

        test.it("refuses capacity for a newly trashed sprint and leaves its capacity unset on restore", function()
            local admin, board, sprint = subject()
            test.eq(steps.one(board, { op = "delete", item = sprint }).status, "applied")
            local result, err = board.call("contract_request", {
                contract = "kickside.work.planning:planning", method = "set_capacity",
                value = { board_id = board.id, sprint_id = sprint, expected_version = 0, unit = "points",
                    rows = { { person = admin.id, amount = 8 } } },
            })
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_sprint_unavailable")
            test.eq(steps.one(board, { op = "restore", item = sprint }).status, "applied")
            local held = steps.call(board, "contract_request", { contract = "kickside.work.planning:planning",
                method = "check_capacity", value = { board_id = board.id, sprint_id = sprint } })
            test.is_nil(held.version)
        end)
    end)
end) }
