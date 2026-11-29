-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local funcs = require("funcs")
local time = require("time")
local test = require("test")
local clock = require("clock")
local database = require("database")
local fixture = require("fixture")
local items = require("items")
local retention = require("retention")
local scoped = require("scoped")
local steps = require("steps")

local function define()
    test.describe("retention instants", function()
        test.it("uses committed timestamps and the supplied sweep instant", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 0 }
            local board = scoped.board(scoped.admin(), declaration)
            local function sweep(at: string): steps.Map
                local run = steps.retention_sweep(nil, function()
                    return assert(funcs.call("app:retention_at", { at = at }))
                end)
                test.is_true(run > 0)
                return steps.call(board, "query", { include_trashed = true })
            end

            sweep(clock.timestamp(time.now()))
            local id = steps.create(board, "task")
            local history = steps.call(board, "list_history", { item = { id = id } })
            local created = assert(time.parse(time.RFC3339, history.entries[1].at))
            local function ready_at(ms: integer): boolean
                local rows = assert(database.with_db(function(db) return retention.ready(db, ms, 200) end))
                for _, row in ipairs(rows) do if row.board_id == board.id then return true end end
                return false
            end
            local created_ms = created:unix_nano() // 1000000
            test.is_false(ready_at(created_ms - 1))
            test.is_true(ready_at(created_ms))

            steps.one(board, { op = "delete", item = id })
            history = steps.call(board, "list_history", { item = { id = id } })
            local deleted = assert(time.parse(time.RFC3339, history.entries[1].at))
            local before, after = clock.timestamp(deleted), clock.timestamp(deleted:add(time.MILLISECOND))
            local function expired(at: string)
                return assert(database.with_db(function(db) return items.expired_trash(db, board.id, at, 10) end))
            end
            test.eq(#expired(before), 0)
            test.eq(expired(after)[1].item_id, id)
            test.eq(sweep(before).items[1].life, "trashed")
            test.eq(#sweep(after).items, 0)

            local facts = steps.call(board, "events", {})
            local purged = 0
            for _, event in ipairs(facts.events) do
                if event.type == "kickside.work.events:item.purged" and event.body.item == id then
                    test.eq(event.body.at, after)
                    purged = purged + 1
                end
            end
            test.eq(purged, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
