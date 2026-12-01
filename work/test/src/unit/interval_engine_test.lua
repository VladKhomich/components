-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Interval fold engine: storage batches of interval shifts and a projection batch folded again.
local row_checks = require("row_checks")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local board_fold = require("board_fold")
local fold_intervals = require("fold_intervals")
local storage = require("storage")

local function board(): fixture.Handle
    return fixture.board({ declaration = fixture.workflow(fixture.fresh_prefix()) })
end

local function person(id: string): { [string]: string }
    return { kind = "user", id = id }
end

local function move(h: fixture.Handle, id: string, transition: string)
    test.eq(steps.one(h, { op = "transition", item = id, transition = transition }).status, "applied")
end

local function define()
    test.describe("intervals", function()
        test.it("closes and opens independent migration intervals in storage batches", function()
            local writes = 0
            local recorder = {
                execute = function(_, _, _) writes = writes + 1; return { rows_affected = 1 }, nil end,
            }
            local tx = (recorder :: unknown) :: storage.Executor
            local batch: storage.FoldBatch = {
                per = 100, board_id = "board", cache = {}, dirty = {}, history = {}, rows = 0, written = {}, usage = {},
            }
            for i = 1, 12 do
                local err = fold_intervals.shift(tx, batch, "board", "item-" .. i, "state", i, "review",
                    "2026-11-30T12:00:00Z", "actor", "todo")
                test.is_nil(err)
            end
            test.is_nil(fold_intervals.flush(tx, batch))
            test.eq(writes, 2, "one statement closes the old intervals and one opens the new intervals")
        end)

        test.it("writes change rows and intervals once when a projection batch is delivered again", function()
            local h = board()
            local epic = steps.create(h, "epic", { title = "E" })
            local story = steps.create(h, "story", { title = "S", estimate = 2, assignee = person("u1") }, epic)
            move(h, story, "start")
            move(h, story, "finish")
            steps.one(h, { op = "delete", item = epic })
            steps.one(h, { op = "restore", item = epic })
            local rows = assert(h.call("events", {})).events
            local changes, spans = row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }), row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_interval WHERE board_id = $1", { h.id })
            test.is_true(changes > 0 and spans > 0)
            local db = assert(database.open())
            local tx = assert(db:begin())
            local events = {}
            for _, r in ipairs(rows) do events[#events + 1] = { seq = r.seq, type = r.type, body = r.body } end
            local _, err = board_fold.fold(tx, db:type(), 100, h.id, events, math.tointeger(tonumber(rows[#rows].seq)) :: integer, 5000)
            test.is_nil(err)
            tx:commit()
            db:release()
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }), changes)
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_interval WHERE board_id = $1", { h.id }), spans)
        end)
    end)
end

return { run = test.run_cases(define) }
