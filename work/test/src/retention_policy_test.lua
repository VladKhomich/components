-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local policy = require("policy")
local operations = require("operations")
local clock = require("clock")

-- A collection allowance includes retained inspection, so every subsequent
-- page resumes its returned keyset even when it removed no rows.
local function prune_all(board_id: string, limit: integer, at: time.Time): (integer,integer)
    local cursor=""
    local removed,pages=0,0
    local instant = clock.deadline(0, at)
    while true do
        local page=assert(steps.retention_prune(board_id,policy.DEFAULTS,limit,cursor,instant))
        test.is_true((page.spent or page.removed)<=limit,"inspection and deletion share the allowance")
        removed=removed+page.removed;pages=pages+1
        if not page.more then return removed,pages end
        if page.removed==0 then test.not_nil(page.cursor);test.is_true(page.cursor~=cursor,"retained candidates advance") end
        cursor=page.cursor or cursor
        assert(pages < 64, "the fixture's committed rows must drain")
    end
end

local sweep = steps.retention_sweep

local function define()
    test.describe("board retention policy", function()
        test.it("bounds command subjects independently of fresh keys", function()
            local h = fixture.board()
            local id = steps.create(h, "task", { title = "Original" })
            for i = 1, 270 do
                local out = assert(h.call("apply", { key = "storage/" .. i, ops = { { op = "set", item = id, values = { title = "Title " .. i } } } }))
                test.eq(out.outcomes[1].status, "applied")
            end
            local subjects: { [string]: boolean } = {}
            local receipts = 0
            for _, fact in ipairs(steps.events(h)) do
                if fact.type == "kickside.work.events:command.recorded" and fact.body.command_key:match("^apply/storage/") then
                    subjects[fact.subject :: string] = true
                    receipts = receipts + 1
                end
            end
            local count = 0
            for _ in pairs(subjects) do count = count + 1 end
            test.eq(receipts, 270)
            test.is_true(count <= 256, "fresh keys share a fixed subject population")
        end)

        test.it("selects only closed intervals at an explicit cutoff", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].intervals = true
            local h = fixture.board({ declaration = declaration })
            local item = steps.create(h, "task", { title = "First" })
            for i = 1, 13 do
                local outcome = steps.one(h, { op = "set", item = item, values = { title = "Revision " .. i } })
                test.eq(outcome.status, "applied")
            end
            local before = steps.call(h, "get_time_in_state", { field = "title", item = { id = item } })
            test.eq(#before.periods, 14)
            local far = time.now():add(366 * 24 * time.HOUR)
            local _, pages = prune_all(h.id, 5, far)
            test.is_true(pages >= 7)
            local after = steps.call(h, "get_time_in_state", { field = "title", item = { id = item } })
            test.eq(#after.periods, 1)
            test.eq(after.periods[1].value, "Revision 13")
        end)

        test.it("collects a completed root visit while retaining the current attempt", function()
            local h = fixture.board({ declaration = {
                key_prefix = fixture.fresh_prefix(), fields = {},
                item_types = { { id = "task", fields = {}, process = "flow" } },
                processes = { { id = "flow", initial = "build", states = {
                    { id = "build", category = "started", kind = "automated", run = { stage = "build", on_pass = "complete" } },
                    { id = "done", category = "completed" },
                }, transitions = {
                    { id = "complete", from = { "build" }, to = "done" },
                    { id = "restart", from = { "done" }, to = "build" },
                } } },
            } })
            local item = steps.create(h, "task")
            local prior = steps.get(h, item).item.visit
            test.eq(steps.one(h, { op = "report", item = item, visit = prior, attempt = 1, outcome = "passed" }).status, "applied")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "restart" }).status, "applied")
            local current = steps.get(h, item).item.visit
            test.neq(current, prior)
            test.eq(#steps.call(h, "list_stage_runs", { item = { id = item } }).stage_runs, 2)

            prune_all(h.id, 5, time.now():add(366 * 24 * time.HOUR))
            local after = steps.call(h, "list_stage_runs", { item = { id = item } }).stage_runs
            test.eq(#after, 1)
            test.eq(after[1].visit, current)
        end)

        test.it("collects a previous regional attempt without dropping the active region", function()
            local h = fixture.board({ declaration = {
                key_prefix = fixture.fresh_prefix(), fields = {},
                item_types = { { id = "task", fields = {}, process = "flow" } },
                processes = { { id = "flow", initial = "parallel", states = {
                    { id = "parallel", category = "started", kind = "parallel", join = "all",
                        regions = { { id = "left", initial = "left_review" }, { id = "right", initial = "right_review" } } },
                    { id = "left_review", category = "started", kind = "automated", run = { stage = "left", on_pass = "pass" } },
                    { id = "right_review", category = "started", kind = "automated", run = { stage = "right" } },
                    { id = "done", category = "completed" },
                }, transitions = { { id = "pass", from = { "left_review" }, to = "done" } } } },
            } })
            local item = steps.create(h, "task")
            local request = { item = { id = item } }
            local before = steps.call(h, "list_stage_runs", request).stage_runs :: { steps.Map }
            test.eq(#before, 2)
            local visits: { [string]: integer } = {}
            for _, run in ipairs(before) do visits[run.state :: string] = run.visit :: integer end
            local reported = steps.one(h, { op = "report", item = item, visit = visits.left_review, attempt = 1, outcome = "passed" })
            test.eq(reported.status, "applied")

            prune_all(h.id, 5, time.now():add(366 * 24 * time.HOUR))
            local after = steps.call(h, "list_stage_runs", request).stage_runs
            test.eq(#after, 1)
            test.eq(after[1].visit, visits.right_review)
        end)

        test.it("preserves the board head and item version on an unchanged pass", function()
            local h = fixture.board()
            local id = steps.create(h, "task", { title = "Unchanged" })
            local before = steps.get(h, id)
            local outcome = steps.one(h, { op = "set", item = id, values = { title = "Unchanged" } })
            test.eq(outcome.status, "unchanged")
            local after = steps.get(h, id)
            test.eq(after.as_of, before.as_of)
            test.eq(after.item.version, before.item.version)
        end)

        test.it("writes only the keyed terminal progress for an unchanged bulk and its replay", function()
            local h = fixture.board()
            operations.gate(h, true)
            for _ = 1, 3 do steps.create(h, "task", { title = "Unchanged" }) end
            local before = #steps.events(h)
            local request = { key = "unchanged-bulk", query = {}, ops_template = { { op = "set", values = { title = "Unchanged" } } } }
            local started = assert(h.call("bulk", request))
            local status = operations.finished(h, started.bulk_id)
            test.eq(status.status, "done")
            test.eq(status.unchanged, 3)
            test.eq(status.processed, 3)
            local events = steps.events(h)
            test.eq(#events, before + 2)
            test.eq(events[before + 1].type, "kickside.work.events:command.recorded")
            test.eq(events[before + 1].body.command_key, "bulk/" .. started.bulk_id .. "/done/3")
            test.eq(events[before + 2].type, "kickside.work.events:bulk.progress")
            test.eq(events[before + 2].body.status, "done")

            local replay = assert(h.call("bulk", request))
            test.eq(replay.bulk_id, started.bulk_id)
            test.eq(replay.status, "done")
            test.eq(#steps.events(h), before + 2)
        end)

        test.it("advances the feed floor when its tombstone expires", function()
            local h = fixture.board()
            steps.call(h, "apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } })
            local id = steps.create(h, "task")
            local cursor = steps.call(h, "list_changes", {}).next
            test.eq(steps.one(h, { op = "delete", item = id }).status, "applied")
            local deletion = steps.call(h, "list_history", { item = { id = id } }).entries[1]
            local purge_at = assert(time.parse(time.RFC3339, deletion.at)):add(24 * time.HOUR + time.MILLISECOND)
            sweep(function(): boolean
                return steps.call(h, "count", { include_trashed = true }).total == 0
            end, function() return steps.retention_run(purge_at) end)
            local purge_seq: integer? = nil
            for _, fact in ipairs(steps.events(h)) do
                if fact.type == "kickside.work.events:item.purged" and fact.body.item == id then purge_seq = fact.seq :: integer end
            end
            test.not_nil(purge_seq)
            local expires = purge_at:add(24 * time.HOUR + time.MILLISECOND)
            sweep(function(): boolean
                return steps.call(h, "list_changes", { cursor = cursor }).gap ~= nil
            end, function() return steps.retention_run(expires) end)
            test.eq(steps.call(h, "list_changes", { cursor = cursor }).gap.floor, purge_seq)
        end)
    end)
end
return { run = test.run_cases(define) }
