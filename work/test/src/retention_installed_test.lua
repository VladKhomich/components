-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")

local function define()
    test.describe("installed retention service", function()
        test.it("purges committed trash without a manual wake", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 0 }
            local board = fixture.board({ declaration = declaration })
            local retired = steps.create(board, "task")
            local kept = steps.create(board, "task")
            test.eq(steps.one(board, { op = "delete", item = retired }).status, "applied")

            steps.wait_for_meta(board.id, "the installed retention service to purge trash", function(): boolean
                local items = steps.call(board, "query", { include_trashed = true }).items :: { steps.Map }
                return #items == 1 and items[1].id == kept
            end)
            local purged = 0
            for _, event in ipairs(steps.events(board)) do
                if event.type == "kickside.work.events:item.purged" and event.body.item == retired then
                    purged = purged + 1
                end
            end
            test.eq(purged, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
