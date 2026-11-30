-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")

local function define()
    test.describe("board retention backlog", function()
        local settings_board: fixture.Handle?
        test.after_each(function()
            if settings_board then
                assert(settings_board.call("unset_setting", { namespace = "kickside.work", key = "retention_batch" }))
                settings_board = nil
            end
        end)

        test.it("drains more than three configured batches after a policy change", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            local board = fixture.board({ declaration = declaration })
            settings_board = board
            local batch = 205
            assert(board.call("set_setting", { namespace = "kickside.work", key = "retention_batch", value = batch }))
            local total = 3 * batch + 1
            for first = 1, total, 50 do
                local creates: { steps.Map } = {}
                for _ = first, math.min(first + 49, total) do creates[#creates + 1] = { op = "create", type = "task" } end
                local applied = assert(steps.apply(board, creates))
                local deletes: { steps.Map } = {}
                for _, outcome in ipairs(applied.outcomes :: { steps.Map }) do
                    test.eq(outcome.status, "applied")
                    deletes[#deletes + 1] = { op = "delete", item = outcome.item }
                end
                local trashed = assert(steps.apply(board, deletes))
                for _, outcome in ipairs(trashed.outcomes :: { steps.Map }) do test.eq(outcome.status, "applied") end
            end

            test.eq(steps.call(board, "count", {}).total, 0)
            test.eq(steps.call(board, "count", { include_trashed = true }).total, total)
            declaration.policy = { trash_days = 0 }
            steps.call(board, "apply_schema", { declaration = declaration })
            steps.wait_for_meta(board.id, "the installed sweeper to drain the board", function(): boolean
                return steps.call(board, "count", { include_trashed = true }).total == 0
            end)
        end)
    end)
end

return { run = test.run_cases(define) }
