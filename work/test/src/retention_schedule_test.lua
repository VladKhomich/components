-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")

local function define()
    test.describe("retention scheduling", function()
        local settings_board: fixture.Handle?
        test.after_each(function()
            if settings_board then
                assert(settings_board.call("unset_setting", { namespace = "kickside.work", key = "trash_days" }))
                settings_board = nil
            end
        end)

        test.it("reads committed application policy on the next board wake", function()
            local board = fixture.board()
            settings_board = board
            local item = steps.create(board, "task")
            test.eq(steps.one(board, { op = "delete", item = item }).status, "applied")
            test.eq(steps.call(board, "count", { include_trashed = true }).total, 1)
            assert(board.call("set_setting", { namespace = "kickside.work", key = "trash_days", value = 0 }))
            local live = steps.create(board, "task")
            steps.wait_for_meta(board.id, "the installed sweep to pick up the committed policy", function(): boolean
                local items = steps.call(board, "query", { include_trashed = true }).items :: { steps.Map }
                return #items == 1 and items[1].id == live
            end)
        end)
    end)
end

return { run = test.run_cases(define) }
