-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Stage run storage: the checkpoint fold, the armed engine deadline and stage run retention.
local board_repo = require("board_repo")
local item_repo = require("item_repo")
local retention = require("retention")
local process_repo = require("process_repo")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local codec = require("codec")
local json = require("json")
local board_fold = require("board_fold")
local stage_fixture = require("stage_fixture")

local transition_process = stage_fixture.transition_process
local report = stage_fixture.report

local function define()
    test.describe("stage progress", function()
        test.it("coalesces checkpoint writes in one fold and preserves terminal ordering", function()
            local h = fixture.board({ declaration = transition_process() })
            local ids, versions = {}, {}
            for i = 1, 4 do
                ids[i] = steps.create(h, "task")
                versions[i] = steps.version(h, ids[i])
            end
            local db = assert(database.open())
            local tx = assert(db:begin())
            local board = assert(board_repo.get(tx, h.id))
            local events = {}
            local function report_fact(id, kind, progress, outcome)
                events[#events + 1] = { seq = board.applied_seq + #events + 1,
                    type = "kickside.work.events:stage." .. kind, body = {
                        item = id, state = "triage", visit = 1, attempt = 1,
                        actor = "test", at = "2026-01-01T00:00:00.000000000Z", progress = progress, outcome = outcome,
                    } }
            end
            for step = 1, 3 do
                for _, id in ipairs(ids) do report_fact(id, "progressed", { step = step }, nil) end
            end
            report_fact(ids[3], "reported", nil, "passed")
            report_fact(ids[4], "reported", { step = 4 }, "passed")

            local writes: {[string]: {[string]: number}} = {}
            local statement_forms = { update = "UPDATE%s+([%w_]+)", insert = "INSERT%s+INTO%s+([%w_]+)", delete = "DELETE%s+FROM%s+([%w_]+)" }
            local probe = {
                query = function(_, statement, args) return tx:query(statement, args) end,
                execute = function(_, statement, args)
                    local operation, target, earliest = "", "", math.huge
                    for verb, form in pairs(statement_forms) do
                        local at, _, name = statement:find(form)
                        if at and at < earliest then operation, target, earliest = verb, name, at end
                    end
                    if operation == "" then operation = (statement:match("^%s*(%a+)") or ""):lower() end
                    local per_table = writes[operation] or {}
                    per_table[target] = (per_table[target] or 0) + 1
                    writes[operation] = per_table
                    return tx:execute(statement, args)
                end,
            }
            local folded, err = board_fold.fold(probe :: any, db:type(), 100, h.id, events, events[#events].seq, 5000)
            assert(folded, steps.detail(err))
            local attempts, items = {}, {}
            for i, id in ipairs(ids) do
                attempts[i] = assert(tx:query([[SELECT progress, outcome FROM kickside_work_stage_run
                    WHERE board_id=$1 AND item_id=$2 AND visit=1 AND attempt=1]], { h.id, id }))[1]
                items[i] = assert(item_repo.get(tx, h.id, id))
            end
            local history = assert(tx:query("SELECT count(*) AS n FROM kickside_work_change WHERE board_id=$1 AND seq>$2",
                { h.id, board.applied_seq }))[1].n
            assert(tx:rollback())
            db:release()

            test.eq(history, #events)
            for i, attempt in ipairs(attempts) do
                test.eq(json.decode(attempt.progress).step, i == 4 and 4 or 3)
                test.eq(codec.text(attempt.outcome), i >= 3 and "passed" or nil)
                test.eq(items[i].version, versions[i] + (i >= 3 and 4 or 3))
            end
            test.eq((writes.update or {}).kickside_work_stage_run, 1, "open attempts share one set-based checkpoint write")
        end)
    end)
    test.describe("stage timeout", function()
        test.it("arms the engine deadline and lets a report finish first", function()
            local h = fixture.board({ declaration = transition_process() })
            local id = steps.create(h, "task")
            local db = assert(database.open())
            local item = assert(item_repo.get(db, h.id, id)); db:release()
            local deadlines = 0
            for _, at in pairs(item.work.timer_due or {}) do
                test.is_true(at > item.work.entered_at); deadlines = deadlines + 1
            end
            test.eq(deadlines, 1)
            report(h, id, 1, "passed")
            test.eq(assert(steps.get(h, id)).item.state, "done")
        end)
    end)
    test.describe("stage run retention", function()
        test.it("drains stage runs when their item is purged", function()
            local d = transition_process(); d.policy = { trash_days = 0 }
            local h = fixture.board({ declaration = d })
            local id = steps.create(h, "task")
            report(h, id, 1, "passed")
            test.is_true(#steps.call(h, "list_stage_runs", { item = { id = id } }).stage_runs > 0)
            steps.one(h, { op = "delete", item = id })
            steps.wait_for_meta(h.id, "the installed sweeper to purge the stage item", function(): boolean
                return steps.call(h, "count", { include_trashed = true }).total == 0
            end)
            steps.retention_sweep(function(): boolean
                local db = assert(database.open())
                local pending, err = retention.pending_item(db, h.id)
                db:release()
                assert(not err, steps.detail(err))
                return pending == nil
            end)
            local db = assert(database.open())
            local runs = assert(process_repo.stage_runs(db, h.id, id, 1))
            db:release()
            test.eq(#runs, 0)
        end)
    end)
end

return { run = test.run_cases(define) }
