-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Field usage under a redelivered fold batch.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local rows = require("rows")
local database = require("database")
local board_fold = require("board_fold")
local domain = require("domain")

local function usage(h: fixture.Handle, id: integer): integer
    return rows.scalar("SELECT COALESCE(SUM(items), 0) AS n FROM kickside_work_field_usage WHERE board_id = $1 AND field_id = $2", { h.id, id })
end

local function define()
    test.describe("evolve", function()
        test.it("counts a redelivered batch once and rolls usage back with items", function()
            local h = fixture.board()
            steps.create(h, "task", { title = "A", estimate = 1 })
            local events: { domain.RawEvent } = {}
            for _, e in ipairs(steps.events(h)) do events[#events + 1] = { seq = e.seq, type = e.type, body = e.body } end
            local db = assert(database.open())
            local tx = assert(db:begin())
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, events[#events].seq, 5000))
            assert(tx:commit())
            db:release()
            test.eq(usage(h, 1), 1)
            test.eq(usage(h, 2), 1)
            local id = steps.get(h, assert(h.call("list_changes", {})).items[1].item_id).item.id
            local _, err = steps.apply(h, { { op = "set", item = id, clear = { "estimate" } }, { op = "set", item = id, values = { missing = 1 } } })
            test.is_nil(err)
            test.eq(usage(h, 2), 1)
            test.eq(steps.get(h, id).item.values.estimate, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
