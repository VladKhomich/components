-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Field usage under a redelivered fold batch and the classification of a first schema.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local rows = require("rows")
local database = require("database")
local board_fold = require("board_fold")
local domain = require("domain")
local schema_plan = require("schema_plan")
local uuid = require("uuid")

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
            test.eq(rows.field_usage(h.id, 1), 1)
            test.eq(rows.field_usage(h.id, 2), 1)
            local id = steps.get(h, assert(h.call("list_changes", {})).items[1].item_id).item.id
            local _, err = steps.apply(h, { { op = "set", item = id, clear = { "estimate" } }, { op = "set", item = id, values = { missing = 1 } } })
            test.is_nil(err)
            test.eq(rows.field_usage(h.id, 2), 1)
            test.eq(steps.get(h, id).item.values.estimate, 1)
        end)

        test.it("classifies the first schema as initial with an empty change list", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            local plan = assert(database.with_db(function(db)
                return schema_plan.plan(db, {}, uuid.v4(), { declaration = d }, nil, true)
            end))
            test.eq(plan.class, "initial")
            test.eq(#plan.changes, 0)
            test.eq(plan.generation, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
