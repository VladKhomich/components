-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local test = require("test")
local process = require("process")
local channel = require("channel")
local time = require("time")
local runner = require("runner")
local fixture = require("fixture")
local database = require("database")
local codec = require("codec")
local policy = require("policy")
local retention = require("retention")
local steps = require("steps")
local clock = require("clock")
local funcs = require("funcs")
local scoped = require("scoped")
local M = {}
local NAME = "kickside.core.retention.service:sweeper_process"
local TOPIC = "kickside.core.retention.changed"
local function trash_board(): fixture.Handle
    local declaration = fixture.declaration(fixture.fresh_prefix())
    declaration.policy = { trash_days = 0 }
    return fixture.board({ declaration = declaration })
end

local function first_of_trash_boards(): fixture.Handle
    local first = trash_board()
    for _ = 1, 8 do
        local other = trash_board()
        if other.id < first.id then first = other end
    end
    return first
end

local function trash_at(board: fixture.Handle, item: string, at: string)
    assert(steps.trusted_append(board, { thread_id = board.id, events = {
        { type = "kickside.work.events:item.deleted", subject = "i:" .. item,
            body = { item = item, actor = board.actor:id(), at = at, source = "retention_schedule_test" } },
    } }))
    assert(board.call("settle", {}))
end

local function life(board: fixture.Handle, item: string): string
    assert(board.call("settle", {}))
    local db = assert(database.open())
    local row = assert(item_repo.get(db, board.id, item))
    db:release()
    return row.life
end

local function start_at(board: fixture.Handle)
    local db = assert(database.open())
    steps.ensure_retention_position(db)
    assert(db:execute([[UPDATE kickside_work_retention SET orphan_after='~',board_after=$1,inclusive=1,
        board_scan='all',pending_page_budget=0,board_through=NULL,discovery_turn=0 WHERE owner_id='work']], { board.id }))
    db:release()
end

local function define()
    test.describe("retention scheduling", function()
        local child: string?
        local settings_board: fixture.Handle?
        local batch_board: fixture.Handle?
        local stop_listening: (() -> ())?
        local registered = false
        test.after_each(function()
            if registered then
                registered = false
                assert(process.registry.unregister(NAME, process.registry.CONSISTENT))
            end
            if stop_listening then
                stop_listening()
                stop_listening = nil
            end
            if settings_board then
                assert(settings_board.call("unset_setting",{namespace="kickside.work",key="trash_days"}))
                settings_board=nil
            end
            if batch_board then
                assert(batch_board.call("unset_setting", { namespace = "kickside.work", key = "cleanup_batch" }))
                batch_board = nil
            end
            if child then
                assert(process.terminate(child))
                child = nil
            end
        end)
        -- Settings 0.3.8 revisions do not wake Core 0.3.17 retention. The
        -- settings-alone reproduction is retained in REPORT6; this asserts the
        -- Work-owned boundary without inventing a Work watcher.
        test.it("reads committed application policy on the next owner invocation", function()
            local h=fixture.board()
            settings_board=h
            local id=steps.create(h,"task")
            steps.one(h,{op="delete",item=id})
            assert(h.call("set_setting",{namespace="kickside.work",key="trash_days",value=0}))
            steps.retention_sweep(function(): boolean
                assert(h.call("settle",{}))
                local db=assert(database.open())
                local item=assert(item_repo.get(db,h.id,id))
                db:release()
                return item.life=="purged"
            end)
        end)
        test.it("reports the deadline and quiesces with future-eligible trash", function()
            local h = trash_board()
            local id = steps.create(h, "task")
            steps.retention_sweep()
            local future = clock.deadline(15000, time.now())
            trash_at(h, id, future.at)
            start_at(h)
            local _, waiting = steps.retention_sweep()
            test.is_false(waiting.needs_continue)
            test.eq(life(h, id), "trashed")
            test.eq(waiting.deadline_ms, future.ns // 1000000 + 1)
            local remaining = assert(tonumber(waiting.deadline_ms)) - (clock.deadline(0, time.now()).ns // 1000000)
            if remaining > 0 then time.after(remaining * time.MILLISECOND):receive() end
            local _, done = steps.retention_sweep(function(): boolean return life(h, id) == "purged" end)
            if done.needs_continue == true then _, done = steps.retention_sweep() end
            test.is_false(done.needs_continue)
            test.eq(life(h, id), "purged")
        end)

        test.it("serves an elapsed board deadline ahead of the rest of discovery", function()
            local a, b = trash_board(), trash_board()
            local h = a.id < b.id and a or b
            batch_board = h
            local id = steps.create(h, "task")
            steps.retention_sweep()
            assert(h.call("set_setting", { namespace = "kickside.work", key = "cleanup_batch", value = 1 }))
            -- Projection writes elsewhere in the harness use the real clock.
            local at = "2000-01-01T00:00:00.123456789Z"
            local deadline_ms = assert(time.parse(time.RFC3339, at)):unix_nano() // 1000000 + 1
            trash_at(h, id, at)
            start_at(h)
            local db = assert(database.open())
            local function eligibility(now_ms: integer)
                local instant = time.unix(now_ms // 1000, (now_ms % 1000) * 1000000):utc()
                local visit = steps.retention_visit(db, h.id, policy.DEFAULTS,
                    { at = instant:format("2006-01-02T15:04:05.000000000Z"), ns = instant:unix_nano() })
                return assert(retention.eligibility(db, db:type(), { visit }))[h.id]
            end
            local before = eligibility(deadline_ms - 1)
            test.is_false(before.due)
            test.eq(before.deadline_ms, deadline_ms)
            test.is_true(eligibility(deadline_ms).due)
            test.eq(life(h, id), "trashed")
            local position = assert(retention.position(db))
            local snapshot = steps.retention_visit(db, h.id, policy.DEFAULTS)
            position.board_after, position.inclusive = h.id, 0
            local tx = assert(db:begin())
            local deadline, err = retention.advance(tx, position, {
                { board_id = h.id, applied_seq = assert(codec.int(assert(tx:query(
                    "SELECT applied_seq FROM kickside_work_board WHERE board_id=$1", { snapshot.board_id }))[1].applied_seq)),
                    due_ms = deadline_ms },
            }, false, false, deadline_ms - 1)
            test.is_nil(err)
            test.eq(deadline, deadline_ms)
            assert(tx:commit())
            db:release()
            steps.retention_run()
            test.eq(life(h, id), "purged", "the next callback must serve the elapsed deadline")
        end)

        test.it("keeps committed eligibility behind a coalesced discovery continuation", function()
            local h = first_of_trash_boards()
            batch_board = h
            local id = steps.create(h, "task")
            steps.retention_sweep()
            assert(h.call("set_setting", { namespace = "kickside.work", key = "cleanup_batch", value = 1 }))
            start_at(h)
            test.is_true(steps.retention_run().needs_continue)
            local db = assert(database.open())
            local position = assert(db:query("SELECT board_after,pending_page_budget FROM kickside_work_retention WHERE owner_id='work'", {}))[1]
            db:release()
            test.eq(position.board_after, h.id, "discovery has passed the target")
            test.is_true((tonumber(position.pending_page_budget) or 0) > 0)
            local mailbox = assert(process.listen(TOPIC))
            stop_listening = function() process.unlisten(mailbox) end
            assert(process.registry.register(NAME, nil, process.registry.CONSISTENT))
            registered = true
            test.eq(steps.one(h, { op = "delete", item = id }).status, "applied")
            assert(h.call("settle", {}))
            local timer = time.after("5s")
            local wake: { [string]: unknown }? = nil
            while not wake do
                local message = channel.select({ mailbox:case_receive(), timer:case_receive() })
                assert(message.channel == mailbox, "committed projection did not deliver the retention wake")
                local change = message.value :: { [string]: unknown }
                if change.kind == "projection_eligibility_changed" and change.thread_id == h.id then
                    wake = change
                end
            end
            local connection = assert(database.open())
            local result, pass_err = runner.on_wakes(connection, tostring(process.pid()), { { kind = "continue" }, wake })
            connection:release()
            assert(result, steps.detail(pass_err))
            test.eq(#result.owner_failures, 0)
            steps.retention_run()
            test.eq(life(h, id), "purged", "the wake must reach the target within two callbacks")
        end)

        test.it("preserves the scheduled cutoff while purging an earlier item", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 0 }
            local board = scoped.board(scoped.admin(), declaration)
            local first, second = steps.create(board, "task"), steps.create(board, "task")
            test.eq(steps.one(board, { op = "delete", item = first }).status, "applied")
            test.eq(steps.one(board, { op = "delete", item = second }).status, "applied")
            local deleted = steps.call(board, "list_history", { item = { id = second } }).entries[1]
            local cutoff = assert(time.parse(time.RFC3339, deleted.at))
            local deadline_ms = cutoff:unix_nano() // 1000000 + 1
            local function sweep(instant: time.Time)
                steps.retention_sweep(nil, function()
                    return assert(funcs.call("app:retention_at", { at = clock.timestamp(instant) }))
                end)
            end
            local function remaining(): { steps.Map }
                return steps.call(board, "query", { include_trashed = true }).items :: { steps.Map }
            end
            sweep(cutoff)
            steps.wait_for_meta(board.id, "the earlier purge", function()
                local items = remaining()
                return #items == 1 and items[1].id == second and items[1].life == "trashed"
            end)
            local due = assert(database.with_db(function(db) return retention.ready(db, deadline_ms, 200) end))
            local scheduled: integer? = nil
            for _, row in ipairs(due) do
                if row.board_id == board.id then scheduled = codec.int(row.retention_due_ms) end
            end
            test.eq(scheduled, deadline_ms)
            sweep(cutoff:add(time.MILLISECOND))
            steps.wait_for_meta(board.id, "the scheduled purge", function()
                return #remaining() == 0
            end)
        end)
        test.it("collects future-eligible trash at the reported deadline without another change", function()
            local pid,err=process.spawn_monitored(NAME,"app:processes")
            test.is_nil(err,steps.detail(err))
            child=pid
            local d=fixture.declaration(fixture.fresh_prefix())
            d.policy={trash_days=0}
            local h=fixture.board({declaration=d})
            local id=steps.create(h,"task")
            local future=clock.deadline(10000, time.now())
            assert(steps.trusted_append(h, {thread_id=h.id,events={{type="kickside.work.events:item.deleted",subject="i:"..id,
                body={item=id,actor=h.actor:id(),at=future.at,source="retention_schedule_test"}}}}))
            assert(h.call("settle",{}))
            local db=assert(database.open())
            test.eq(assert(item_repo.get(db,h.id,id)).life,"trashed")
            db:release()
            steps.wait_for_meta(h.id, "future scheduled purge",function(): boolean
                assert(h.call("settle",{}))
                local db=assert(database.open())
                local item=assert(item_repo.get(db,h.id,id))
                db:release()
                return item.life=="purged"
            end)
        end)
    end)
end
return { run = test.run_cases(define) }
