-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local test = require("test")
local time = require("time")
local uuid = require("uuid")
local json = require("json")
local sql = require("sql")
local clock = require("clock")
local fixture = require("fixture")
local items = require("items")
local operation_steps = require("operation_steps")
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
                steps.wait_for_slot(operation.job_id :: string)
                test.eq(steps.call(board, "bulk_status", { bulk_id = operation.bulk_id }).status, "done")
                started[#started + 1] = operation
            end

            local db = assert(sql.get("app:db"))
            local dialect = db:type()
            local future = clock.offset(1, time.now())
            local first = assert(operations.retirement_candidate(db, dialect, board.id, future))
            local second = assert(operations.retirement_candidate(db, dialect, board.id, future,
                assert(json.encode({ at = first.retention_at, id = first.operation_id }))))
            local selected = { [first.operation_id :: string] = true, [second.operation_id :: string] = true }
            test.eq(first.eligible, 1)
            test.eq(second.eligible, 1)
            test.is_true(selected[started[1].bulk_id :: string])
            test.is_true(selected[started[2].bulk_id :: string])
            local premature, premature_err = operations.retirement_candidate(db, dialect, board.id, first.retention_at :: string)
            test.is_nil(premature_err)
            test.is_nil(premature)
            local by_key = { [first.key :: string] = first.operation_id, [second.key :: string] = second.operation_id }
            test.eq(by_key.second, started[2].bulk_id)
            local exhausted, exhausted_err = operations.retirement_candidate(db, dialect, board.id, future,
                assert(json.encode({ at = second.retention_at, id = second.operation_id })))
            test.is_nil(exhausted_err)
            test.is_nil(exhausted)
            db:release()
        end)

        test.it("keeps an expired key reserved until its owner is retired", function()
            local board = fixture.board()
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local expired_id, replacement_id = uuid.v4(), uuid.v4()
            local key = "expired-transaction-key"
            local context = assert(json.encode({ captured_at = "2000-01-01T00:00:00Z" }))
            assert(operations.insert(tx, board.id, expired_id, "bulk", key, "old", board.actor:id(), context, {}))
            assert(operations.cancel(tx, board.id, expired_id))
            local cutoff = clock.timestamp(time.now())
            local visible, lookup_err = operations.get(tx, db:type(), board.id, nil, "bulk", key, cutoff)
            test.is_nil(lookup_err)
            test.is_nil(visible)
            local inserted, insert_err = operations.insert(tx, board.id, replacement_id, "bulk", key, "new",
                board.actor:id(), context, {})
            test.is_nil(insert_err)
            test.is_false(inserted)
            local candidate = assert(operations.retirement_candidate(tx, db:type(), board.id, cutoff))
            test.eq(candidate.operation_id, expired_id)
            test.eq(candidate.eligible, 1)
            test.is_true(assert(operations.delete_retirable(tx, db:type(), board.id, expired_id, cutoff)))
            test.is_true(assert(operations.insert(tx, board.id, replacement_id, "bulk", key, "new",
                board.actor:id(), context, {})))
            assert(tx:rollback())
            db:release()
        end)

        test.it("holds an expired operation key until the retention owner releases it", function()
            local board = fixture.board()
            local key = "retained-operation-key"
            local expired_id = uuid.v4()
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            assert(operations.insert(tx, board.id, expired_id, "bulk", key, "expired-request", board.actor:id(),
                assert(json.encode({ captured_at = "2000-01-01T00:00:00Z" })), {}))
            assert(operations.cancel(tx, board.id, expired_id))
            assert(tx:commit())
            db:release()

            local request = { key = key, query = {}, ops_template = { { op = "set", values = { title = "Reuse" } } } }
            local result, err = board.call("bulk", request)
            if result then
                -- The installed sweeper may release this old owner before the call.
                -- Success is valid only if that exact owner has already gone.
                test.is_nil(err)
                local check = assert(sql.get("app:db"))
                local previous, lookup_err = operations.get(check, check:type(), board.id, expired_id)
                check:release()
                test.is_nil(lookup_err)
                test.is_nil(previous, "the expired owner must be removed before the key is reused")
                test.is_true(result.bulk_id ~= expired_id)
                steps.wait_for_slot(result.job_id :: string)
                test.eq(steps.call(board, "bulk_status", { bulk_id = result.bulk_id }).status, "done")
                return
            end
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.eq(err:details().code, "idempotency_conflict")
            -- Retention may release the owner between the conflict and this lookup.
            local check = assert(sql.get("app:db"))
            local owner, lookup_err = operations.get(check, check:type(), board.id, nil, "bulk", key)
            check:release()
            test.is_nil(lookup_err)
            if owner then
                test.eq(owner.operation_id, expired_id)
                test.eq(owner.kind, "bulk")
                test.eq(owner.status, "cancelled")
            end

            steps.retention_sweep(function(): boolean
                return steps.count_rows("kickside_work_operation", board.id) == 0
            end, function() return steps.retention_run(time.now():add(366 * 24 * time.HOUR)) end)
            local reused = steps.call(board, "bulk", request)
            test.is_true(reused.bulk_id ~= expired_id)
            steps.wait_for_slot(reused.job_id :: string)
            test.eq(steps.call(board, "bulk_status", { bulk_id = reused.bulk_id }).status, "done")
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

            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local old = "2000-01-01T00:00:00.000000000Z"
            local cuts = { trash = old, tombstone = old, audit = old, interval = old }
            local principal = board.actor:id()
            local pending = assert(retention.prune_page(tx, db:type(), board.id, 20, nil, cuts, seq - 1))
            test.is_false(pending.more)
            test.eq(assert(receipts.get(tx, board.id, stored_key, principal, live_boundary)).seq, seq)
            local expired, expired_err = receipts.get(tx, board.id, stored_key, principal, seq)
            test.is_nil(expired_err)
            test.is_nil(expired)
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

        test.it("includes a retained purged item in the rank replay population", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 0 }
            local board = fixture.board({ declaration = declaration })
            local live = steps.create(board, "task")
            local retired = steps.create(board, "task")
            steps.one(board, { op = "delete", item = retired })
            steps.wait_for_meta(board.id, "purged rank identity", function(): boolean
                return steps.call(board, "count", { include_trashed = true }).total == 1
            end)
            local db = assert(sql.get("app:db"))
            test.eq(assert(items.count(db, board.id)), 2)
            local rank = assert(items.rank_page(db, board.id, 2, 0))
            db:release()
            test.eq(#rank, 2)
            local present = { [rank[1].item_id :: string] = true, [rank[2].item_id :: string] = true }
            test.is_true(present[live])
            test.is_true(present[retired])
        end)

        test.it("retires an eventless cancelled operation by its audit cutoff", function()
            local board = fixture.board()
            steps.create(board, "task", { estimate = 1 })
            local before = steps.call(board, "events", {})
            operation_steps.gate(board, false)
            local started = operation_steps.bulk(board, "cancelled-before-write")
            local id = assert(started.bulk_id)
            test.eq(steps.call(board, "cancel_bulk", { bulk_id = id }).status, "cancelled")
            operation_steps.gate(board, true)
            steps.wait_for_slot(started.job_id)
            local after = steps.call(board, "events", {})
            test.eq(#after.events, #before.events)
            test.eq(after.max_pruned_seq, before.max_pruned_seq)

            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local future = clock.offset(1, time.now())
            local row = assert(operations.retirement_candidate(tx, db:type(), board.id, future))
            test.eq(row.operation_id, id)
            test.eq(row.key, "cancelled-before-write")
            test.eq(row.eligible, 1)
            local early, early_err = operations.delete_retirable(tx, db:type(), board.id, id, row.retention_at :: string)
            test.is_nil(early_err)
            test.is_false(early)
            test.is_true(assert(operations.delete_retirable(tx, db:type(), board.id, id, future)))
            assert(tx:rollback())
            db:release()
            test.eq(steps.call(board, "bulk_status", { bulk_id = id }).status, "cancelled")
        end)

        test.it("does not query the next row class when its allowance is exhausted", function()
            local db = assert(sql.get("app:db"))
            local removed, more, err = retention.page(db, "unused_retention_fixture_table", "id",
                "board_id = $1", { "unused" }, 0)
            db:release()
            test.is_nil(err)
            test.eq(removed, 0)
            test.is_true(more)
        end)

        test.it("completes overlapping checkpoint advances with opposite board orders", function()
            local ids = { fixture.board().id, fixture.board().id }
            table.sort(ids)
            local db = assert(sql.get("app:db"))
            local position = assert(retention.position(db))
            local now = time.now():unix_nano() // 1000000
            local boards = assert(db:query("SELECT board_id, applied_seq FROM kickside_work_board WHERE board_id IN ($1, $2) ORDER BY board_id", ids))
            local first = { board_id = ids[1], applied_seq = boards[1].applied_seq :: integer }
            local second = { board_id = ids[2], applied_seq = boards[2].applied_seq :: integer }
            local function advance(tx: sql.Transaction, checkpoints: { typeof(first) }, executor: sql.Transaction?): error?
                local _, err = retention.advance(executor or tx, position, checkpoints, false, false, now)
                if err then
                    tx:rollback()
                    return err
                end
                local _, commit_err = tx:commit()
                return commit_err
            end

            local forward = assert(db:begin())
            local postgres = db:type() == sql.type.POSTGRES
            local finished = channel.new(1)
            if postgres then
                local locked = assert(forward:query("SELECT board_id FROM kickside_work_board WHERE board_id = $1 FOR NO KEY UPDATE", { ids[1] }))
                test.eq(#locked, 1)
                local reverse = assert(db:begin())
                local started = channel.new(1)
                local first_update = true
                local executor = {
                    execute = function(_, statement: string, params: any)
                        if not first_update then return reverse:execute(statement, params) end
                        first_update = false
                        -- Signal before waiting for the held row or after locking the other row.
                        local waits = params[5] == ids[1]
                        if waits then started:send(true) end
                        local result, err = reverse:execute(statement, params)
                        if not waits then started:send(true) end
                        return result, err
                    end,
                    query = function(_, statement: string, params: any) return reverse:query(statement, params) end,
                }
                coroutine.spawn(function() finished:send({ err = advance(reverse, { second, first }, executor :: any) }) end)
                local deadline = time.after("15s")
                local result = channel.select({ started:case_receive(), deadline:case_receive() })
                assert(result.channel == started, "reverse advance reaches its first checkpoint")
            end

            local forward_err = advance(forward, { first, second })
            local reverse_err: error?
            if postgres then
                local deadline = time.after("15s")
                local result = channel.select({ finished:case_receive(), deadline:case_receive() })
                assert(result.channel == finished, "reverse advance completes")
                reverse_err = result.value.err
            else
                reverse_err = advance(assert(db:begin()), { second, first })
            end
            db:release()
            assert(not forward_err, steps.detail(forward_err))
            assert(not reverse_err, steps.detail(reverse_err))
        end)
    end)
end

return { run = test.run_cases(define) }
