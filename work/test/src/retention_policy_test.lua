-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local comments = require("comments")
local item_repo = require("item_repo")
local test = require("test")
local funcs = require("funcs")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local tables = require("tables")
local rows = require("rows")
local policy = require("policy")
local operations = require("operations")
local clock = require("clock")
local OLD = "2000-01-01T00:00:00.000000000Z"

local count = steps.count_rows

local function set_count(board_id: string, item_id: string): integer
    local db = assert(database.open())
    local rows = assert(db:query("SELECT COUNT(*) AS n FROM " .. tables.names(board_id).set .. " WHERE item_id = $1", { item_id }))
    db:release()
    return tonumber(rows[1].n) :: integer
end

-- A collection allowance includes retained inspection, so every subsequent
-- page resumes its returned keyset even when it removed no rows.
local function prune_all(board_id: string, limit: integer, at: steps.Deadline?): (integer,integer)
    local total=0
    for _,name in ipairs({"receipt","key_alias","change","interval","generation","approval","stage_run","job","visibility","comment"}) do
        total=total+count("kickside_work_" .. name,board_id)
    end
    local cursor=""
    local removed,pages=0,0
    while true do
        local page=assert(steps.retention_prune(board_id,policy.DEFAULTS,limit,cursor,at))
        test.is_true((page.spent or page.removed)<=limit,"inspection and deletion share the allowance")
        removed=removed+page.removed;pages=pages+1
        if not page.more then return removed,pages end
        if page.removed==0 then test.not_nil(page.cursor);test.is_true(page.cursor~=cursor,"retained candidates advance") end
        cursor=page.cursor or cursor
        assert(pages<=total*3+32,"a stable fixture drains within its candidate and deletion work")
    end
end

local sweep = steps.retention_sweep

local function define()
    test.describe("board retention policy", function()
        test.it("selects deleted comments at the committed boundary in bounded pages", function()
            local board = fixture.board()
            local item = steps.create(board, "task")
            local retained = steps.one(board, { op = "comment", item = item, body = "Retained" }).comment
            local boundary: integer = 0
            for first = 1, 203, 50 do
                local ops: { steps.Map } = {}
                for _ = first, math.min(first + 49, 203) do ops[#ops + 1] = { op = "comment", item = item, body = "Expired" } end
                local created = assert(steps.apply(board, ops))
                local removals: { steps.Map } = {}
                for _, outcome in ipairs(created.outcomes :: { steps.Map }) do
                    test.eq(outcome.status, "applied")
                    removals[#removals + 1] = { op = "comment", item = item, comment = outcome.comment, delete = true }
                end
                local deleted = assert(steps.apply(board, removals))
                for _, outcome in ipairs(deleted.outcomes :: { steps.Map }) do test.eq(outcome.status, "applied") end
                boundary = deleted.seq :: integer
            end
            local db = assert(database.open())
            local tx = assert(db:begin())
            test.eq(#assert(comments.retirable_page(tx, board.id, nil, 0, 100)), 0)
            for _, expected in ipairs({ 100, 100, 3 }) do
                local page = assert(comments.retirable_page(tx, board.id, nil, boundary, 100))
                test.eq(#page, expected)
                local ids: { string } = {}
                for _, row in ipairs(page) do ids[#ids + 1] = row.comment_id :: string end
                test.eq(assert(comments.delete_ids(tx, board.id, ids)), expected)
            end
            test.eq(#assert(comments.retirable_page(tx, board.id, nil, boundary, 100)), 0)
            assert(tx:rollback())
            db:release()
            local current = steps.call(board, "list_comments", { item = { id = item } }).comments
            test.eq(#current, 1)
            test.eq(current[1].comment_id, retained)
        end)

        test.it("does not turn receipt age into a deadline or an eligibility rule", function()
            local board = fixture.board()
            local ops = { { op = "create", type = "task", values = { title = "One item" } } }
            local options = { key = "receipt-age" }
            local original = assert(steps.apply(board, ops, options))
            local db = assert(database.open())
            local snapshot = clock.deadline(40 * 3600000, time.now())
            local visit = steps.retention_visit(db, board.id, policy.DEFAULTS, snapshot)
            local result = assert(rows.eligibility(db, db:type(), { visit }))[board.id]
            db:release()
            test.is_false(result.due)
            test.is_true(result.deadline_ms > snapshot.ns // 1000000)
            local retry = assert(steps.apply(board, ops, options))
            test.eq(retry.outcomes[1].item, original.outcomes[1].item)
        end)

        test.it("replays the same retirement after Core loses its response", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.policy = { trash_days = 1 }
            local board = fixture.board({ declaration = declaration })
            local item = steps.create(board, "task")
            local added = steps.one(board, { op = "comment", item = item, body = "Gone" })
            test.eq(added.status, "applied")
            local db = assert(database.open())
            assert(db:execute("CREATE TABLE IF NOT EXISTS app_work_retirement_retry (board_id TEXT PRIMARY KEY,phase INTEGER NOT NULL,names TEXT NOT NULL)", {}))
            assert(db:execute("INSERT INTO app_work_retirement_retry VALUES ($1,0,'')", { board.id }))
            db:release()
            test.eq(steps.one(board, { op = "delete", item = item }).status, "applied")
            local deletion = steps.call(board, "list_history", { item = { id = item } }).entries[1]
            local at = assert(time.parse(time.RFC3339, deletion.at)):add(24 * time.HOUR + time.MILLISECOND)
            sweep(function(): boolean
                local phase = assert(database.with_db(function(ex)
                    return ex:query("SELECT phase FROM app_work_retirement_retry WHERE board_id=$1", { board.id })
                end))[1].phase
                return tonumber(phase) == 2
            end, function()
                local out, err = funcs.call("app:retention_at", { at = clock.timestamp(at) })
                if err then
                    test.eq(err:kind(), errors.UNAVAILABLE)
                    test.eq(err:details().code, "fixture_retirement_response_lost")
                    return { needs_continue = true }
                end
                return out :: steps.Map
            end)
            local found = steps.call(board, "contract_request", { contract = "kickside.core:threads", method = "find",
                value = { thread_id = board.id, subject = "c:" .. added.comment } })
            test.eq(found.subject_version, 0)
        end)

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
            local far = clock.deadline(366 * 86400000, time.now())
            local _, pages = prune_all(h.id, 5, far)
            test.is_true(pages >= 7)
            local after = steps.call(h, "get_time_in_state", { field = "title", item = { id = item } })
            test.eq(#after.periods, 1)
            test.eq(after.periods[1].value, "Revision 13")
        end)

        test.it("ages past visits and failed local jobs while preserving current visits", function()
            local h = fixture.board()
            local id = steps.create(h, "task")
            local db = assert(database.open())
            for i = 1, 13 do
                assert(db:execute([[INSERT INTO kickside_work_approval (board_id,item_id,visit,actor,decision,at)
                    VALUES ($1,$2,0,$3,'approve',$4)]], { h.id, id, tostring(i), OLD }))
                assert(db:execute([[INSERT INTO kickside_work_stage_run (board_id,item_id,visit,attempt,state,started)
                    VALUES ($1,$2,0,$3,'old',$4)]], { h.id, id, i, OLD }))
                assert(db:execute([[INSERT INTO kickside_work_job (board_id,job_id,job_type,key,status,failed_at)
                    VALUES ($1,$2,'migration','old','failed',$3)]], { h.id, "storage/" .. i, OLD }))
            end
            local item = assert(item_repo.get(db, h.id, id))
            assert(db:execute([[INSERT INTO kickside_work_approval (board_id,item_id,visit,actor,decision,at)
                VALUES ($1,$2,$3,'current','approve',$4)]], { h.id, id, item.visit, OLD }))
            assert(db:execute([[INSERT INTO kickside_work_stage_run (board_id,item_id,visit,attempt,state,started)
                VALUES ($1,$2,$3,1,'current',$4)]], { h.id, id, item.visit, OLD }))
            db:release()
            local _,pages=prune_all(h.id,5)
            test.is_true(pages>=8)
            test.eq(count("kickside_work_approval",h.id),1)
            test.eq(count("kickside_work_stage_run",h.id),1)
            test.eq(count("kickside_work_job",h.id," AND status='failed'"),0)
        end)

        test.it("keeps root and regional current visits after another region advances", function()
            local h=fixture.board({declaration={key_prefix=fixture.fresh_prefix(),fields={},
                item_types={{id="task",fields={},process="flow"}},processes={{id="flow",initial="parallel",states={
                    {id="parallel",category="started",kind="parallel",join="all",regions={{id="left",initial="review"},{id="right",initial="review"}}},
                    {id="review",category="started"},{id="done",category="completed"}},
                    transitions={{id="pass",from={"review"},to="done"}}}}}})
            local id=steps.create(h,"task")
            local db=assert(database.open())
            local item=assert(item_repo.get(db,h.id,id))
            local visits={item.work.visit,item.work.region_data.left.visit,item.work.region_data.right.visit}
            for _,visit in ipairs(visits) do
                assert(db:execute([[INSERT INTO kickside_work_approval (board_id,item_id,visit,actor,decision,at)
                    VALUES ($1,$2,$3,'actor','approve',$4)]],{h.id,id,visit,OLD}))
                assert(db:execute([[INSERT INTO kickside_work_stage_run (board_id,item_id,visit,attempt,state,started)
                    VALUES ($1,$2,$3,1,'review',$4)]],{h.id,id,visit,OLD}))
            end
            db:release()
            test.eq(prune_all(h.id,5),0)
            test.eq(count("kickside_work_approval",h.id),3)
            test.eq(count("kickside_work_stage_run",h.id),3)
            test.eq(steps.one(h,{op="transition",item=id,transition="pass",region="left"}).status,"applied")
            test.eq(prune_all(h.id,5),2)
            test.eq(count("kickside_work_approval",h.id),2)
            test.eq(count("kickside_work_stage_run",h.id),2)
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
            local receipts = count("kickside_work_receipt", h.id)
            local request = { key = "unchanged-bulk", query = {}, ops_template = { { op = "set", values = { title = "Unchanged" } } } }
            local started = assert(h.call("bulk", request))
            local status = operations.finished(h, started.bulk_id)
            test.eq(status.status, "done")
            test.eq(status.unchanged, 3)
            test.eq(status.processed, 3)
            test.eq(count("kickside_work_receipt", h.id), receipts + 1)
            local events = steps.events(h)
            test.eq(#events, before + 2)
            test.eq(events[before + 1].type, "kickside.work.events:command.recorded")
            test.eq(events[before + 1].body.command_key, "bulk/" .. started.bulk_id .. "/done/3")
            test.eq(events[before + 2].type, "kickside.work.events:bulk.progress")
            test.eq(events[before + 2].body.status, "done")

            local replay = assert(h.call("bulk", request))
            test.eq(replay.bulk_id, started.bulk_id)
            test.eq(replay.status, "done")
            test.eq(count("kickside_work_receipt", h.id), receipts + 1)
            test.eq(#steps.events(h), before + 2)
        end)

        test.it("indexes each retained row class by board and collection position", function()
            local db = assert(database.open())
            local query = db:type() == "postgres" and "SELECT indexname AS name, indexdef AS definition FROM pg_indexes WHERE schemaname = current_schema()"
                or "SELECT name, sql AS definition FROM sqlite_master WHERE type = 'index' AND sql IS NOT NULL"
            local indexes = assert(db:query(query, {}))
            db:release()
            local definitions: { [string]: string } = {}
            for _, index in ipairs(indexes) do definitions[index.name :: string] = index.definition :: string end
            for _, class in ipairs({
                { name = "item_expiry", column = "life, life_at", predicate = "life" },
                { name = "key_alias_expiry", column = "at" },
                { name = "change_at", column = "at" },
                { name = "interval_expiry", column = "ended_at", predicate = "ended_at" },
                { name = "generation_expiry", column = "applied_at" },
                { name = "receipt_expiry", column = "seq, command_key" },
                { name = "approval_age", column = "at" },
                { name = "stage_run_age", column = "(coalesce(finished, started)" },
                { name = "job_failed", column = "failed_at", predicate = "failed" },
                { name = "job_done", column = "job_id", predicate = "done" },
                { name = "field_unused", column = "field_id", predicate = "items" },
                { name = "plugin_converged", column = "plugin", predicate = "active" },
                { name = "purge_pending", column = "life_at, item_id", predicate = "purge_pending" },
                { name = "visibility_floor", column = "seq" },
                { name = "operation_expiry", column = "(substr", predicate = "status" },
            }) do
                local definition = definitions["kickside_work_" .. class.name]
                test.not_nil(definition, class.name)
                test.is_true(definition:lower():gsub("%(+", "("):gsub("coalesce%(", "(coalesce("):find("(board_id, " .. class.column, 1, true) ~= nil, definition)
                if class.predicate then
                    test.is_true(definition:find("WHERE", 1, true) ~= nil, definition)
                    test.is_true(definition:find(class.predicate, 1, true) ~= nil, definition)
                end
            end
        end)

        test.it("purges expired trash through a trusted version-checked event and preserves live items", function()
            local h = fixture.board()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1 }, fields = { { code = "labels", form = "text", cardinality = "set", index = "key" } } } }))
            local labels: { string } = {}
            for i = 1, 505 do labels[i] = "tag" .. i end
            local expired = steps.create(h, "task", { title = "Expired", labels = labels })
            local live = steps.create(h, "task", { title = "Live" })
            test.eq(steps.one(h, { op = "comment", item = expired, body = "Owned" }).status, "applied")
            test.eq(steps.one(h, { op = "link", item = expired, type = "blocks", target = { item = live } }).status, "applied")
            test.eq(steps.one(h, { op = "delete", item = expired }).status, "applied")
            local version = steps.version(h, expired)
            local deletion = steps.call(h, "list_history", { item = { id = expired } }).entries[1]
            local at = assert(time.parse(time.RFC3339, deletion.at)):add(24 * time.HOUR + time.MILLISECOND)
            local function invoke() return steps.retention_run(at) end
            sweep(function(): boolean
                return steps.call(h, "count", { include_trashed = true }).total == 1
            end, invoke)
            local event = steps.events(h)
            local found = false
            for _, e in ipairs(event) do
                if e.type == "kickside.work.events:item.purged" then found = true; test.eq(e.body.item, expired) end
            end
            test.is_true(found)
            local db = assert(database.open())
            local item = assert(item_repo.get(db, h.id, expired))
            db:release()
            test.eq(item.version, version + 1)
            test.is_nil(next(item.document))
            test.eq(assert(h.call("get", { item = { id = live } })).item.values.title, "Live")
            sweep(function(): boolean
                return count("kickside_work_comment", h.id) == 0 and count("kickside_work_link", h.id) == 0 and set_count(h.id, expired) == 0
            end, invoke)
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
