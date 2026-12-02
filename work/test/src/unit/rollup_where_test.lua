-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local rollup_fixture = require("rollup_fixture")
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local schema_repo = require("schema_repo")
local board_fold = require("board_fold")
local domain = require("domain")

local function define()
    test.describe("rollup predicates", function()
        test.it("keeps predicate evaluation atomic with generated rows and idempotent on replay", function()
            local d = rollup_fixture.predicate_declaration()
            d.fields[1].track = true
            local h = fixture.board({ declaration = d })
            local p = steps.create(h, "parent")
            local child = steps.create(h, "child", { points = 2 }, p)
            local db = assert(sql.get("app:db"))
            local board = assert(board_repo.get(db, h.id))
            local field = board.model.fields.points.id
            local seq = board.applied_seq + 1
            local events: { domain.RawEvent } = { { seq = seq, type = "kickside.work.events:item.changed", body = {
                item = child, patch = { { f = field, v = 8, before = 2 } }, actor = h.actor:id(), at = "2026-11-04T00:00:00Z",
            } } }
            local history = assert(fixture.count(db, "SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }))
            local tx = assert(db:begin())
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, seq, 5000))
            local parent = assert(item_repo.get(tx, h.id, p))
            test.is_true(parent.document[tostring(board.model.fields.some.id)].p)
            test.is_true(parent.document[tostring(board.model.fields.every.id)].p)
            test.eq(parent.version, 1)
            tx:rollback()
            test.is_false(assert(steps.get(h, p)).item.values.some)
            tx = assert(db:begin())
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, seq, 5000)); assert(tx:commit())
            test.is_true(assert(steps.get(h, p)).item.values.some)
            local usage = assert(schema_repo.field_usage(db, h.id))
            tx = assert(db:begin())
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, seq, 5000)); assert(tx:commit())
            test.eq(assert(schema_repo.field_usage(db, h.id))[board.model.fields.some.id], usage[board.model.fields.some.id])
            test.eq(assert(fixture.count(db, "SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id })), history + 1)
            db:release()
        end)
    end)
end
return { run = test.run_cases(define) }
