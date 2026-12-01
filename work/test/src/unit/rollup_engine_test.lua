-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
local schema_repo = require("schema_repo")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
type Map = { [string]: unknown }

local declaration = require("rollup_fixture").declaration

local function values(h: fixture.Handle, id: string): Map
    return (assert(steps.get(h, id)).item :: Map).values :: Map
end

local function define()
    test.describe("rollups", function()
        test.it("stores aggregate values through apply and read and preserves parent version and history", function()
            local h = fixture.board({ declaration = declaration() })
            local p = steps.create(h, "parent")
            test.eq(values(h, p).count, 0)
            local version = steps.version(h, p)
            local a = steps.create(h, "child", { points = 2, cost = "0.1", title = "A", due = "2026-01-01T00:00:00Z", priority = "high" }, p)
            local b = steps.create(h, "child", { points = 5, cost = "0.2", title = "B", due = "2026-02-01T00:00:00Z", priority = "low" }, p)
            local v = values(h, p)
            test.eq(v.count, 2); test.eq(v.total, 7); test.eq(v.costs, "0.3")
            test.eq(v.minimum, 2); test.eq(v.maximum, 5); test.eq(v.average, "3.5")
            test.eq(v.first, "2026-01-01T00:00:00.000000000Z"); test.eq(v.last, "2026-02-01T00:00:00.000000000Z")
            test.eq(v.recent, "B"); test.eq(v.ranked, "B")
            test.eq(steps.version(h, p), version)
            test.eq(#assert(h.call("list_history", { item = { id = p } })).entries, 1)
            test.eq(steps.one(h, { op = "transition", item = a, transition = "finish" }).status, "applied")
            test.eq(values(h, p).done, "50")
            test.eq(steps.one(h, { op = "transition", item = b, transition = "cancel" }).status, "applied")
            test.eq(values(h, p).done, "100")
            steps.one(h, { op = "rank", item = a, after = b })
            test.eq(values(h, p).ranked, "A"); test.eq(values(h, p).recent, "B")
            steps.one(h, { op = "set", item = a, values = { points = 9 } })
            test.eq(values(h, p).total, 14)
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local usage = assert(schema_repo.field_usage(db, h.id))
            test.eq(usage[board.model.fields.total.id], 1)
            db:release()
        end)
    end)
end

return { run = test.run_cases(define) }
