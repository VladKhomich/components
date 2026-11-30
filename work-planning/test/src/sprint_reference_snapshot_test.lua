-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local function subject()
    local admin = scoped.admin()
    local board = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "kickside.work.planning:pack")
    local sprint = steps.create(board, "sprint", { planning_name = "Period", planning_start = "2026-11-01", planning_end = "2026-11-14" })
    local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint } })
    return admin, board, sprint, item
end

local function resolve(admin, board, item, interleave)
    return funcs.new():with_actor(admin.actor):with_scope(admin.scope):with_context(interleave)
        :call("app:planning_capability", { method = "resolve",
            request = { board_id = board.id, item = item, work_date = "2026-11-10" } })
end

return { run = test.run_cases(function()
    test.describe("Planning sprint reference snapshots", function()
        test.it("refuses to resolve across a committed sprint date change", function()
            local admin, board, sprint, item = subject()
            local result, err = resolve(admin, board, item, { planning_edit_after = "plugin_context", planning_interleaved_sprint = sprint })
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_snapshot_stale")
        end)

        test.it("refuses capacity replacement when its admitted sprint stamp is stale", function()
            local admin, board, sprint = subject()
            local result, err = funcs.new():with_actor(admin.actor):with_scope(admin.scope)
                :with_context({ planning_edit_after = "get", planning_interleaved_sprint = sprint })
                :call("app:work_call", { op = "contract_request", request = {
                    contract = "kickside.work.planning:planning", method = "set_capacity",
                    value = { board_id = board.id, sprint_id = sprint, expected_version = 0, unit = "points",
                        rows = { { person = admin.id, amount = 8 } } },
                } })
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_snapshot_stale")
            local read = steps.call(board, "contract_request", { contract = "kickside.work.planning:planning",
                method = "check_capacity", value = { board_id = board.id, sprint_id = sprint } })
            test.is_nil(read.version)
        end)
    end)
end) }
