-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local database = require("database")
local retention = require("retention")

local function define()
    test.describe("retention board discovery", function()
        test.it("visits sixty command-created boards in bounded keyset pages", function()
            local admin = scoped.admin()
            local ids: { string } = {}
            for i = 1, 60 do ids[i] = scoped.board(admin, fixture.declaration(fixture.fresh_prefix())).id end
            table.sort(ids)
            local position = {
                board_after = ids[1], board_through = ids[#ids], inclusive = 1, board_scan = "all",
                discovery_turn = 0, pending_page_budget = 0,
            }
            local db = assert(database.open())
            local index = 1
            while index <= #ids do
                local page = assert(retention.boards(db, position, 7))
                test.is_true(#page > 0)
                test.is_true(#page <= 7)
                for _, row in ipairs(page) do
                    local id = row.board_id :: string
                    if id == ids[index] then index = index + 1 end
                    test.is_true(id > position.board_after or position.inclusive == 1 and id == position.board_after)
                    position.board_after, position.inclusive = id, 0
                end
            end
            test.eq(#assert(retention.boards(db, position, 7)), 0)
            db:release()
        end)
    end)
end

return { run = test.run_cases(define) }
