-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local sql = require("sql")
local fixture = require("fixture")
local retention = require("retention")
local steps = require("steps")

local OLD = "2000-01-01T00:00:00.000000000Z"

local function count(tx: sql.Transaction, statement: string, params: { unknown }): integer
    local rows = assert(tx:query(statement, params))
    return tonumber(rows[1].n) :: integer
end

local function define()
    test.describe("deleted comment retention", function()
        test.it("collects deleted comments independently of their living item", function()
            local h = fixture.board()
            local id = steps.create(h, "task")
            local added = steps.one(h, { op = "comment", item = id, body = "expire" })
            local deleted = assert(steps.apply(h, { { op = "comment", item = id, comment = added.comment, delete = true } }))
            test.eq(deleted.outcomes[1].status, "applied")
            local seq = deleted.seq :: integer
            local comments = "SELECT COUNT(*) AS n FROM kickside_work_comment WHERE board_id = $1 AND comment_id = $2"
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local cuts = { trash = OLD, tombstone = OLD, audit = OLD, interval = OLD }
            local pending = assert(retention.prune_page(tx, db:type(), h.id, 100, nil, cuts, seq - 1))
            test.is_false(pending.more)
            test.eq(count(tx, comments, { h.id, added.comment }), 1)
            local due = assert(retention.prune_page(tx, db:type(), h.id, 100, nil, cuts, seq))
            test.is_false(due.more)
            test.eq(count(tx, comments, { h.id, added.comment }), 0)
            test.eq(count(tx, "SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND item_id = $2 AND life = 'live'", { h.id, id }), 1)
            assert(tx:rollback())
            db:release()
            test.eq(assert(steps.get(h, id)).item.life, "live")
        end)
    end)
end

return { run = test.run_cases(define) }
