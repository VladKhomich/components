-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Rank fold replay and throughput in the projection transaction.
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local test = require("test")
local time = require("time")
local fixture = require("fixture")
local steps = require("steps")
local rows = require("rows")
local database = require("database")
local board_fold = require("board_fold")
local domain = require("domain")

type Map = { [string]: unknown }

local function item(h: fixture.Handle, id: string): Map
    return assert(steps.get(h, id)).item :: Map
end

local function define()
    test.describe("rank", function()
        test.it("folds stale neighbor bounds deterministically across replay", function()
            local h = fixture.board()
            local a, b, c = steps.create(h, "task"), steps.create(h, "task"), steps.create(h, "task")
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local first = board.applied_seq + 1
            local events: { domain.RawEvent } = {
                { seq = first, type = "kickside.work.events:item.deleted", body = { item = b, at = "2026-11-04T00:00:00Z" } },
                { seq = first + 1, type = "kickside.work.events:item.ranked", body = { item = a, after = b, before = c } },
                { seq = first + 2, type = "kickside.work.events:item.ranked", body = { item = c, after = a, before = b } },
            }
            local keys: { string } = {}
            for i = 1, 2 do
                local tx = assert(db:begin())
                assert(board_fold.fold(tx, db:type(), 100, h.id, events, first + 2, 5000))
                keys[i] = assert(item_repo.get(tx, h.id, a)).rank :: string
                tx:rollback()
            end
            db:release()
            test.eq(keys[1], keys[2])
            test.is_true(keys[1] < (item(h, c).rank :: string))
        end)

        test.it("benchmarks rank fold throughput with durable history and replay", function()
            local h = fixture.board()
            local a, b = steps.create(h, "task"), steps.create(h, "task")
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local events: { domain.RawEvent } = {}
            for i = 1, 1000 do
                events[i] = { seq = board.applied_seq + i, type = "kickside.work.events:item.ranked",
                    body = { item = a, after = i % 2 == 0 and b or nil, before = i % 2 == 1 and b or nil, actor = h.actor:id(), at = "2026-11-04T00:00:00Z" } }
            end
            local tx = assert(db:begin())
            local start = time.now():unix_nano()
            assert(board_fold.fold(tx, db:type(), 100, h.id, events, events[#events].seq :: integer, 5000))
            assert(tx:commit())
            local elapsed = (time.now():unix_nano() - start) / 1e9
            assert(db:execute([[CREATE TABLE IF NOT EXISTS app_work_rank_benchmark
                (board_id TEXT PRIMARY KEY, engine TEXT, moves INTEGER, seconds DOUBLE PRECISION, moves_per_second DOUBLE PRECISION)]]))
            assert(db:execute("INSERT INTO app_work_rank_benchmark VALUES ($1, $2, $3, $4, $5)",
                { h.id, db:type(), 1000, elapsed, 1000 / elapsed }))
            local replay = assert(db:begin())
            assert(board_fold.fold(replay, db:type(), 100, h.id, events, events[#events].seq :: integer, 5000))
            assert(replay:commit())
            db:release()
            test.eq(rows.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1 AND kind = 'rank'", { h.id }), 1000)
            test.eq(steps.version(h, a), 1)
        end)
    end)
end

return { run = test.run_cases(define) }
