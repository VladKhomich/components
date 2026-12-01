-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local comments = require("comments")
local item_repo = require("item_repo")
local test = require("test")
local funcs = require("funcs")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local rows = require("rows")
local policy = require("policy")
local clock = require("clock")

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
            test.eq(current[1].id, retained)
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
                local pending, err = database.with_db(function(ex) return rows.pending_item(ex, h.id) end)
                assert(not err, steps.detail(err))
                return pending == nil
            end, invoke)
        end)
    end)
end

return { run = test.run_cases(define) }
