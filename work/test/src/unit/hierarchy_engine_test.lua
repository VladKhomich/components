-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Fold batch budget and tree revalidation for descendant moves.
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local board_fold = require("board_fold")
local domain = require("domain")

local function define()
    test.describe("hierarchy bounds", function()
        test.it("counts affected descendants toward the fold batch budget", function()
            local h = fixture.board()
            local root, target = steps.create(h, "task"), steps.create(h, "task")
            local child = steps.create(h, "task", nil, root)
            steps.create(h, "task", nil, child)
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local first = board.applied_seq + 1
            local events: { domain.RawEvent } = {
                { seq = first, type = "kickside.work.events:item.parented", body = { item = root, parent = target } },
                { seq = first + 1, type = "kickside.work.events:item.changed", body = { item = target, patch = {} } },
            }
            local tx = assert(db:begin())
            local folded = assert(board_fold.fold(tx, db:type(), 100, h.id, events, first + 1, 3))
            tx:rollback()
            test.eq(folded.last_seq, first)
            db:release()
        end)

        test.it("revalidates depth and cycles when earlier prepared moves change the tree", function()
            local h = fixture.board()
            local a, b = steps.create(h, "task"), steps.create(h, "task")
            local chain = a
            for _ = 1, 3 do chain = steps.create(h, "task", nil, chain) end
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local first = board.applied_seq + 1
            local events: { domain.RawEvent } = {
                { seq = first, type = "kickside.work.events:item.parented", body = { item = b, parent = chain } },
                { seq = first + 1, type = "kickside.work.events:item.parented", body = { item = a, parent = b } },
            }
            local tx = assert(db:begin())
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, first + 1, 5000))
            local loaded = assert(item_repo.get(tx, h.id, a))
            test.is_nil(loaded.parent_id)
            tx:rollback()
            db:release()
        end)
    end)
end

return { run = test.run_cases(define) }
