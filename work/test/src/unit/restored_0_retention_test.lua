-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local sql = require("sql")
local fixture = require("fixture")
local comments = require("comments")
local steps = require("steps")

local function define()
    test.describe("deleted comment retention", function()
        test.it("collects deleted comments independently of their living item", function()
            local h = fixture.board()
            local id = steps.create(h, "task")
            local added = steps.one(h, { op = "comment", item = id, body = "expire" })
            local deleted = assert(steps.apply(h, { { op = "comment", item = id, comment = added.comment, delete = true } }))
            test.eq(deleted.outcomes[1].status, "applied")
            local seq = deleted.seq :: integer
            local db = assert(sql.get("app:db"))
            local pending = assert(comments.retirable_page(db, h.id, nil, seq - 1, 100))
            test.eq(#pending, 0)
            local due = assert(comments.retirable_page(db, h.id, nil, seq, 100))
            db:release()
            test.eq(#due, 1)
            test.eq(due[1].comment_id, added.comment)
            test.eq(assert(steps.get(h, id)).item.life, "live")
        end)
    end)
end

return { run = test.run_cases(define) }
