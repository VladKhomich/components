-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local operations = require("operations")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

return { run = test.run_cases(function()
    test.describe("Planning sprint close limit", function()
        test.it("refuses 200 unfinished members and closes at 199 after a Work bulk edit", function()
            local admin = scoped.admin()
            local board = scoped.board(admin, {
                key_prefix = fixture.fresh_prefix(),
                fields = { { code = "title", form = "text" } },
                item_types = { { id = "task", process = "delivery", fields = { "title" } } },
                processes = { { id = "delivery", initial = "open", states = { { id = "open", category = "started" } } } },
            })
            local plugin = "kickside.work.planning:plugin"
            steps.call(board, "apply_schema", { declaration = { plugins = { { use = plugin } } },
                plugin_configs = { [plugin] = { issue_types = { "task" } } } })
            steps.ready(board)
            local sprint = steps.create(board, "sprint", {
                planning_name = "Period", planning_start = "2026-11-01", planning_end = "2026-11-14",
            })
            test.eq(steps.one(board, { op = "transition", item = sprint, transition = "start" }).status, "applied")

            local first
            for batch = 1, 4 do
                local ops = {}
                for _ = 1, 50 do
                    ops[#ops + 1] = { op = "create", type = "task", values = { planning_sprint = { board = board.id, item = sprint } } }
                end
                local created = steps.call(board, "apply", { ops = ops })
                test.is_true(created.applied, "seed sprint members in batch " .. batch)
                if batch == 1 then first = created.outcomes[1].key end
            end
            local contract = "kickside.work.planning:sprints"
            local preview = { contract = contract, method = "plan_close", value = { board_id = board.id, sprint_id = sprint } }
            local result, err = board.call("contract_request", preview)
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_rollover_limit")
            local reduced = steps.call(board, "bulk", { key = "reduce-sprint", query = {
                where = { field = "key", op = "eq", value = assert(first) },
            }, ops_template = { { op = "set", clear = { "planning_sprint" } } } })
            test.eq(operations.finished(board, reduced).applied, 1)
            local ready = steps.call(board, "contract_request", preview)
            test.eq(#ready.snapshot.members, 199)
            local closed, close_err = board.call("contract_request", { contract = contract, method = "close",
                value = { key = "limit", snapshot = ready.snapshot, token = ready.token } })
            assert(closed, "close 199 members: " .. steps.detail(close_err))
            test.is_true(closed.applied)
            test.eq(#closed.outcomes, 200)
            test.eq(steps.call(board, "count", {
                where = { field = "planning_sprint", op = "eq", value = { board = board.id, item = sprint } },
            }).total, 0)
            test.eq(assert(steps.get(board, sprint)).item.state, "closed")
        end)
    end)
end) }
