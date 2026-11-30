-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local time = require("time")
local test = require("test")
local clock = require("clock")
local database = require("database")
local fixture = require("fixture")
local items = require("items")
local policy = require("policy")
local retention = require("retention")
local rules = require("rules")
local steps = require("steps")

local function define()
    test.describe("retention instants", function()
        test.it("sets the next deadline at the strict trash cutoff and uses the supplied sweep instant", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 1 }
            local board = fixture.board({ declaration = declaration })
            local item = steps.create(board, "task")
            local live = steps.create(board, "task")
            test.eq(steps.one(board, { op = "delete", item = item }).status, "applied")
            local event = steps.call(board, "list_history", { item = { id = item } }).entries[1]
            local deleted = assert(time.parse(time.RFC3339, event.at))
            local at = deleted:add(24 * time.HOUR)
            local after = at:add(time.MILLISECOND)
            local deadline = deleted:unix_nano() // 1000000 + 86400001
            local effective = assert(policy.effective(policy.DEFAULTS, declaration.policy))

            local db = assert(database.open())
            test.eq(#assert(items.expired_trash(db, board.id, clock.timestamp(deleted), 1)), 0)
            local selected = assert(items.expired_trash(db, board.id, clock.timestamp(deleted:add(time.MILLISECOND)), 1))
            test.eq(#selected, 1)
            test.eq(selected[1].item_id, item)
            local before = assert(rules.prepare(board.id, 0, 0, nil, effective, clock.deadline(0, at), {}))
            local waiting = assert(retention.eligibility(db, db:type(), { before }))[board.id]
            test.is_false(waiting.due)
            test.eq(waiting.deadline_ms, deadline)
            local elapsed = assert(rules.prepare(board.id, 0, 0, nil, effective, clock.deadline(0, after), {}))
            test.is_true(assert(retention.eligibility(db, db:type(), { elapsed }))[board.id].due)
            db:release()

            steps.retention_sweep(nil, function()
                return assert(funcs.call("app:retention_at", { at = clock.timestamp(at) }))
            end)
            test.eq(steps.call(board, "count", { include_trashed = true }).total, 2)
            steps.retention_sweep(function()
                return steps.call(board, "count", { include_trashed = true }).total == 1
            end, function()
                return assert(funcs.call("app:retention_at", { at = clock.timestamp(after) }))
            end)
            local remaining = steps.call(board, "query", { include_trashed = true }).items :: { steps.Map }
            test.eq(remaining[1].id, live)
            local purged = 0
            for _, fact in ipairs(steps.events(board)) do
                if fact.type == "kickside.work.events:item.purged" and fact.body.item == item then
                    test.eq(fact.body.at, clock.timestamp(after))
                    purged = purged + 1
                end
            end
            test.eq(purged, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
