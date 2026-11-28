-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local database = require("database")
local steps = require("steps")

local function define()
    test.describe("fleet retention", function()
        test.it("collects an expired receipt and saves a position on the first sweep", function()
            local board = fixture.board()
            assert(steps.apply(board, { { op = "create", type = "task" } }, { key = "first-sweep" }))
            local db = assert(database.open())
            test.is_true(steps.prune_events(db, board.id) > 0)
            assert(db:execute("DELETE FROM kickside_work_retention WHERE owner_id = 'work'", {}))
            steps.retention_sweep()
            local position = assert(db:query("SELECT owner_id FROM kickside_work_retention WHERE owner_id = 'work'", {}))
            db:release()
            test.eq(steps.count_rows("kickside_work_receipt", board.id, " AND command_key = 'first-sweep'"), 0)
            test.eq(#position, 1)
        end)

        local cleanup: { () -> () } = {}
        test.after_each(function()
            local pending = cleanup
            cleanup = {}
            for i = #pending, 1, -1 do pending[i]() end
        end)

        test.it("visits all 60 UUID boards once per discovery round in byte order", function()
            local sample = fixture.board()
            steps.retention_sweep()
            local db = assert(database.open())
            cleanup[#cleanup + 1] = function() db:release() end
            local prefix = "ffffffff-ffff-4ffe-8fff-"
            local ids: { string } = {}
            for n = 1, 60 do
                ids[n] = prefix .. (n % 2 == 0 and "a" or "F") .. string.format("%011x", n)
            end
            table.sort(ids)
            local seed = assert(db:begin())
            for _, id in ipairs(ids) do
                assert(seed:execute("INSERT INTO kickside_thread (id, thread_class) VALUES ($1, 'work.board')", { id }))
                cleanup[#cleanup + 1] = function()
                    assert(db:execute("DELETE FROM kickside_work_board WHERE board_id = $1", { id }))
                    assert(db:execute("DELETE FROM kickside_thread WHERE id = $1", { id }))
                end
                local result = assert(seed:execute([[WITH source AS (
                    SELECT * FROM kickside_work_board WHERE board_id = $1
                ) INSERT INTO kickside_work_board
                    (board_id,key_prefix,generation,schema_version,compiled,digest,applied_seq,counter,tombstone_floor_seq,created_at,updated_at)
                    SELECT $2,key_prefix,generation,schema_version,compiled,digest,0,0,0,created_at,updated_at FROM source]],
                    { sample.id, id }))
                assert(result.rows_affected == 1)
            end
            assert(seed:commit())
            assert(sample.call("set_setting", { namespace = "kickside.work", key = "cleanup_batch", value = 1 }))
            cleanup[#cleanup + 1] = function()
                assert(sample.call("unset_setting", { namespace = "kickside.work", key = "cleanup_batch" }))
            end
            for round = 1, 2 do
                assert(db:execute([[UPDATE kickside_work_retention SET orphan_after = '~', board_after = $1,
                    inclusive = 0, board_scan = 'all', board_through = NULL, discovery_turn = 0, pending_page_budget = 0
                    WHERE owner_id = 'work']], { prefix }))
                for n = 1, #ids - 1 do
                    test.is_true(steps.retention_run().needs_continue)
                    local position = assert(db:query("SELECT board_after, board_through FROM kickside_work_retention WHERE owner_id = 'work'", {}))[1]
                    test.eq(position.board_through, ids[#ids], "round " .. round .. " upper bound")
                    test.eq(position.board_after, ids[n], "round " .. round .. " visit " .. n)
                end
                test.is_false(steps.retention_run().needs_continue)
            end
        end)

        test.it("closes a discovery lap while larger board IDs are still being inserted", function()
            local sample = fixture.board()
            steps.retention_sweep()
            local db = assert(database.open())
            cleanup[#cleanup + 1] = function() db:release() end
            local prefix = "ffffffff-ffff-4fff-8fff-"
            local first = prefix .. "000000000001"
            local function insert(n: integer)
                local id = prefix .. string.format("%012d", n)
                assert(db:execute("INSERT INTO kickside_thread (id, thread_class) VALUES ($1, 'work.board')", { id }))
                cleanup[#cleanup + 1] = function()
                    assert(db:execute("DELETE FROM kickside_work_board WHERE board_id=$1", { id }))
                    assert(db:execute("DELETE FROM kickside_thread WHERE id=$1", { id }))
                end
                assert(db:execute([[INSERT INTO kickside_work_board
                    (board_id,key_prefix,generation,schema_version,compiled,digest,applied_seq,counter,tombstone_floor_seq,created_at,updated_at)
                    SELECT $1,key_prefix,generation,schema_version,compiled,digest,0,0,0,created_at,updated_at
                    FROM kickside_work_board WHERE board_id=$2]], { id, sample.id }))
            end
            insert(1)
            insert(2)
            assert(db:execute([[UPDATE kickside_work_retention SET orphan_after='~',board_after=$1,
                inclusive=1,board_scan='all',pending_page_budget=0 WHERE owner_id='work']], { first }))
            assert(sample.call("set_setting", { namespace = "kickside.work", key = "cleanup_batch", value = 1 }))
            cleanup[#cleanup + 1] = function()
                assert(sample.call("unset_setting", { namespace = "kickside.work", key = "cleanup_batch" }))
            end
            test.is_true(steps.retention_run().needs_continue)
            insert(3)
            test.is_false(steps.retention_run().needs_continue, "new keys belong to the next lap")
        end)

        test.it("reopens discovery after bounded pending pages use its allowance", function()
            local hot, target = fixture.board(), fixture.board()
            if hot.id < target.id then hot, target = target, hot end
            steps.retention_sweep()
            cleanup[#cleanup + 1] = function()
                local db = assert(database.open())
                assert(db:execute("DELETE FROM kickside_work_visibility WHERE board_id=$1 AND item_id LIKE 'inspect-%'", { hot.id }))
                assert(db:execute("DELETE FROM kickside_work_receipt WHERE board_id=$1 AND command_key='rediscover'", { target.id }))
                db:release()
            end
            local db = assert(database.open())
            assert(db:execute([[WITH RECURSIVE ids(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM ids WHERE n<1000)
                INSERT INTO kickside_work_visibility (board_id,item_id,seq,document,at)
                SELECT $1,'inspect-' || CAST(n AS text),n,'{}','2099-01-01T00:00:00.000000000Z' FROM ids]], { hot.id }))
            assert(db:execute("UPDATE kickside_work_board SET retention_after='',retention_due_ms=0,tombstone_floor_seq=1000 WHERE board_id=$1", { hot.id }))
            test.is_true(steps.prune_events(db, target.id) >= 1)
            assert(db:execute([[INSERT INTO kickside_work_receipt (board_id,command_key,request_hash,principal,at,result,seq)
                VALUES ($1,'rediscover','hash','fixture','2000-01-01T00:00:00.000000000Z','{}',1)]], { target.id }))
            assert(db:execute([[UPDATE kickside_work_retention SET orphan_after='~',board_after=$1,
                inclusive=1,board_scan='pending',pending_page_budget=1 WHERE owner_id='work']], { target.id }))
            db:release()
            assert(hot.call("set_setting", { namespace = "kickside.work", key = "retention_batch", value = 205 }))
            cleanup[#cleanup + 1] = function()
                assert(hot.call("unset_setting", { namespace = "kickside.work", key = "retention_batch" }))
            end
            local first = steps.retention_run()
            test.is_true(first.needs_continue)
            test.is_true(first.deleted <= 205, "the pending page is bounded")
            steps.retention_run()
            steps.retention_run()
            test.eq(steps.count_rows("kickside_work_receipt", target.id, " AND command_key='rediscover'"), 0)
        end)

        test.it("bounds directory passes while one board drains many pages", function()
            local boards: { fixture.Handle } = {}
            for i = 1, 12 do boards[i] = fixture.board() end
            table.sort(boards, function(a, b) return a.id < b.id end)
            local hot, sentinel = boards[1], boards[#boards - 1]
            cleanup[#cleanup + 1] = function()
                local db = assert(database.open())
                assert(db:execute("DELETE FROM kickside_work_receipt WHERE board_id=$1 AND command_key LIKE 'fleet-%'", { hot.id }))
                db:release()
            end
            local db = assert(database.open())
            local boundary = steps.prune_events(db, hot.id)
            local existing = fixture.count(db, "SELECT COUNT(*) AS n FROM kickside_work_receipt WHERE board_id = $1 AND seq <= $2", { hot.id, boundary })
            assert(db:execute([[WITH RECURSIVE ids(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM ids WHERE n<901)
                INSERT INTO kickside_work_receipt (board_id,command_key,request_hash,principal,at,result,seq)
                SELECT $1,'fleet-' || CAST(n AS text),'hash','fixture','2000-01-01T00:00:00.000000000Z','{}',$2 FROM ids]], { hot.id, boundary }))
            steps.ensure_retention_position(db)
            assert(db:execute([[UPDATE kickside_work_retention SET orphan_after='~',board_after='',inclusive=0,
                board_scan='all',pending_page_budget=0,board_through=NULL,discovery_turn=0 WHERE owner_id='work']], {}))
            db:release()

            for _, setting in ipairs({ { key = "cleanup_batch", value = 1 }, { key = "retention_batch", value = 205 } }) do
                assert(hot.call("set_setting", { namespace = "kickside.work", key = setting.key, value = setting.value }))
                cleanup[#cleanup + 1] = function()
                    assert(hot.call("unset_setting", { namespace = "kickside.work", key = setting.key }))
                end
            end
            local visits, removed, settled = 0, 0, false
            for _ = 1, 100 do
                local result = steps.retention_run()
                removed = removed + (tonumber(result.deleted) or 0)
                local connection = assert(database.open())
                local position = assert(connection:query("SELECT board_after FROM kickside_work_retention WHERE owner_id='work'", {}))
                connection:release()
                if position[1].board_after == sentinel.id then visits = visits + 1 end
                if result.needs_continue ~= true then
                    settled = true
                    break
                end
            end
            test.is_true(settled, "fleet sweep did not reach quiescence")
            test.eq(removed, 901 + existing)
            test.eq(steps.count_rows("kickside_work_receipt", hot.id, " AND command_key LIKE 'fleet-%'"), 0)
            test.is_true(visits <= 2, "an idle board was visited " .. visits .. " times while one board drained")
        end)
    end)
end

return { run = test.run_cases(define) }
