-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local time = require("time")
local codec = require("codec")
local clock = require("clock")
local database = require("database")
local fixture = require("fixture")
local operations = require("operations")
local receipts = require("receipts")
local retention = require("retention")
local steps = require("steps")

local function define()
    test.describe("retention selection", function()
        test.it("pages terminal operations by committed age and key", function()
            local board = fixture.board()
            local started: { steps.Map } = {}
            for _, key in ipairs({ "first", "second" }) do
                local operation = steps.call(board, "bulk", { key = key, query = {},
                    ops_template = { { op = "set", values = { title = key } } } })
                steps.wait_for_job(operation.job_id :: string, function(job): boolean
                    return job.status == "pending" and job.scheduled_at == nil
                end)
                test.eq(steps.call(board, "bulk_status", { bulk_id = operation.bulk_id }).status, "done")
                started[#started + 1] = operation
            end

            local db = assert(database.open())
            local dialect = db:type()
            local future = clock.offset(1, time.now())
            local first = assert(operations.retirement_candidate(db, dialect, board.id, future))
            local second = assert(operations.retirement_candidate(db, dialect, board.id, future, nil, nil,
                codec.encode({ at = first.retention_at, id = first.operation_id })))
            local selected = { [first.operation_id :: string] = true, [second.operation_id :: string] = true }
            test.eq(first.eligible, 1)
            test.eq(second.eligible, 1)
            test.is_true(selected[started[1].bulk_id :: string])
            test.is_true(selected[started[2].bulk_id :: string])
            local premature, premature_err = operations.retirement_candidate(db, dialect, board.id, first.retention_at :: string)
            test.is_nil(premature_err)
            test.is_nil(premature)
            local named = assert(operations.retirement_candidate(db, dialect, board.id, future, "bulk", "second"))
            test.eq(named.operation_id, started[2].bulk_id)
            local exhausted, exhausted_err = operations.retirement_candidate(db, dialect, board.id, future, nil, nil,
                codec.encode({ at = second.retention_at, id = second.operation_id }))
            test.is_nil(exhausted_err)
            test.is_nil(exhausted)
            db:release()
        end)

        test.it("collects a receipt only when the supplied sequence reaches its committed fact", function()
            local board = fixture.board()
            local ops = { { op = "create", type = "task" } }
            local key = "retained"
            local first = assert(steps.apply(board, ops, { key = key }))
            local seq = first.seq :: integer
            test.is_true(assert(steps.apply(board, ops, { key = key })).replayed)
            local live_boundary = steps.call(board, "events", {}).max_pruned_seq :: integer
            test.is_true(live_boundary < seq)
            local fact = steps.events(board, seq)[1]
            test.eq(fact.type, "kickside.work.events:command.recorded")
            local stored_key = assert(fact.body.command_key) :: string

            local db = assert(database.open())
            local tx = assert(db:begin())
            local old = "2000-01-01T00:00:00.000000000Z"
            local cuts = { trash = old, tombstone = old, audit = old, interval = old }
            local principal = board.actor:id()
            local pending = assert(retention.prune_page(tx, db:type(), board.id, 20, nil, cuts, seq - 1))
            test.is_false(pending.more)
            test.eq(assert(receipts.get(tx, board.id, stored_key, principal, live_boundary)).seq, seq)
            local due = assert(retention.prune_page(tx, db:type(), board.id, 2, nil, cuts, seq))
            test.eq(due.removed, 1)
            test.eq(due.spent, 2)
            test.is_true(due.more)
            local found, err = receipts.get(tx, board.id, stored_key, principal, live_boundary)
            test.is_nil(err)
            test.is_nil(found)
            assert(tx:rollback())
            db:release()
            test.eq(assert(steps.apply(board, ops, { key = key })).seq, seq)
        end)

        test.it("does not query the next row class when its allowance is exhausted", function()
            local db = assert(database.open())
            local removed, more, err = retention.page(db, "unused_retention_fixture_table", "id",
                "board_id = $1", { "unused" }, 0)
            db:release()
            test.is_nil(err)
            test.eq(removed, 0)
            test.is_true(more)
        end)
    end)
end

return { run = test.run_cases(define) }
