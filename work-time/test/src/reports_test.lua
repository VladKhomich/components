-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local base64 = require("base64")
local sql = require("sql")
local time = require("time")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local PLUGIN = "kickside.work.time:plugin"
local SCOPE = "kickside.work.time:logged_time"
local ORIGINAL = "time_original_minutes"
local REMAINING = "time_remaining_minutes"

local function ok(reply)
    test.eq(reply.status, 200, reply.raw)
    return reply.body.data
end

local function setup(restricted, entry_visibility)
    local admin = scoped.admin()
    local board = scoped.board(admin)
    local declaration = { plugins = { { use = PLUGIN } } }
    if restricted then
        declaration.fields = { { code = "level", form = "text", index = "key" } }
        declaration.item_types = { { id = "task", process = "delivery", parent_types = { false, "story", "task" },
            fields = { "title", "estimate", "labels", "level" } } }
        declaration.visibility = { field = "level", bypass = "admin", levels = {
            { id = "private", holders = { { user = admin.id } } },
        } }
    end
    ok(admin.http("POST", "/" .. board.id .. "/apply_schema", {
        declaration = declaration,
        plugin_configs = { [PLUGIN] = { item_types = { "task" }, entry_visibility = entry_visibility or "all" } },
    }))
    local attachment
    steps.wait_for(board.id, "Time attachment ready", function()
        local plugin = steps.call(board, "get_schema", {}).plugins[1]
        attachment = plugin.attachment_id
        return plugin.lifecycle.state == "ready"
    end)
    return admin, board, attachment
end

local function path(board, suffix)
    return "/" .. board.id .. "/time/" .. suffix
end

local function date(offset)
    return time.now():utc():add((offset or 0) * 24 * time.HOUR):format("2006-01-02")
end

local function create(actor, board, item, key, minutes)
    return ok(actor.http("POST", path(board, "worklogs"), {
        item = item, key = key, minutes = minutes, work_date = date(), note = "quoted,\"note\"",
    }))
end

return { run = test.run_cases(function()
    test.describe("Work Time reports", function()
        test.it("reports the optional Planning capability as unavailable on a Time-only board", function()
            local admin, board = setup()
            local item = steps.create(board, "task")
            local logged = create(admin, board, item, "without-sprint", 15)
            local listing = ok(admin.http("GET", path(board, "worklogs?item=" .. item)))
            test.eq(listing.entries[1].id, logged.id)
            test.is_nil(listing.entries[1].sprint)
            local reply = admin.http("POST", path(board, "totals"), {
                sprint = item, group_by = "sprint", from = date(), to = date(),
            })
            test.eq(reply.status, 400, reply.raw)
            test.eq(reply.body.details.code, "planning_report_unavailable", reply.raw)
        end)

        test.it("reports only direct time where Work denies the hierarchy filter", function()
            local admin, board = setup(true)
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local root = steps.create(board, "task")
            local hidden = steps.create(board, "task", { level = "private" }, root)
            local leaf = steps.create(board, "task", nil, hidden)
            create(admin, board, root, "root", 5)
            create(admin, board, hidden, "hidden-parent", 60)
            create(admin, board, leaf, "visible-leaf", 15)

            local visible = assert(member.call("get", { item = { id = leaf } }, board.id)).item
            test.is_nil(visible.parent)
            local query = "/" .. board.id .. "/query"
            local membership = { where = { field = "path_under", op = "has", value = root } }
            test.eq(#ok(admin.http("POST", query, membership)).items, 2)
            local denied = member.http("POST", query, membership)
            test.eq(denied.status, 403, denied.raw)
            test.eq(denied.body.details.code, "field_denied", denied.raw)

            local selected = ok(member.http("POST", path(board, "totals"), { item = root }))
            test.eq(selected.direct_minutes, 5)
            test.eq(selected.subtree, "unavailable")
            test.is_nil(selected.subtree_minutes)
            test.is_nil(selected.cursor)
            local full = ok(admin.http("POST", path(board, "totals"), { item = root }))
            test.eq(full.direct_minutes, 5)
            test.eq(full.subtree_minutes, 80)
            test.is_nil(full.subtree)

            local csv = member.http("GET", path(board, "export.csv?item=" .. root))
            test.eq(csv.status, 200, csv.raw)
            test.not_nil(csv.raw:find('"subtree"', 1, true), csv.raw)
            test.not_nil(csv.raw:find('"unavailable"', 1, true), csv.raw)
        end)

        test.it("keeps a hidden worklog key out of an empty page continuation", function()
            local admin, board = setup(true)
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local hidden = steps.create(board, "task", { level = "private" })
            local visible = steps.create(board, "task")
            local secret = ok(admin.http("POST", path(board, "worklogs"), {
                item = hidden, key = "hidden-first", minutes = 60, work_date = date(-1),
            }))
            local expected = create(admin, board, visible, "visible-second", 15)
            local route = path(board, "worklogs?limit=1&from=" .. date(-1) .. "&to=" .. date())
            local first = ok(member.http("GET", route))
            test.eq(#first.entries, 0)
            local decoded = assert(base64.decode(first.cursor))
            test.is_nil(decoded:find(secret.id, 1, true))
            local cursor = first.cursor:gsub("([^%w])", function(ch) return string.format("%%%02X", string.byte(ch)) end)
            local second = ok(member.http("GET", route .. "&cursor=" .. cursor))
            test.eq(second.entries[1].id, expected.id)
        end)

        test.it("keeps invisible Time matches out of normal reads and refuses incomplete selections", function()
            local admin, board = setup(true)
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local visible = steps.create(board, "task")
            local hidden = steps.create(board, "task", { level = "private" })
            create(admin, board, visible, "scope-visible", 10)
            local request = { scopes = { { id = SCOPE, where = { minutes = { gt = 0 } } } } }
            local complete = assert(member.call("query", {
                scopes = request.scopes, require_complete = true,
            }, board.id))
            test.eq(#complete.items, 1)
            test.eq(complete.items[1].id, visible)

            create(admin, board, hidden, "scope-hidden", 60)
            local page = assert(member.call("query", request, board.id))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, visible)
            test.eq(assert(member.call("count", request, board.id)).total, 1)
            local _, err = member.call("query", {
                scopes = request.scopes, require_complete = true,
            }, board.id)
            test.not_nil(err)
            test.eq(err:kind(), errors.CONFLICT)
            test.eq(err:details().code, "selection_incomplete")
            for name in pairs(err:details()) do test.eq(name, "code") end
            test.is_nil(page.incomplete or nil)
            test.eq(steps.call(board, "count", request).total, 2)
        end)

        test.it("applies Time membership before filters, grouping and Work pagination", function()
            local admin, board = setup()
            local first = steps.create(board, "task", { title = "Logged first" })
            local second = steps.create(board, "task", { title = "Logged second" })
            local excluded = steps.create(board, "task", { title = "No time" })
            create(admin, board, first, "scope-first", 15)
            create(admin, board, second, "scope-second", 20)
            local request = {
                scopes = { { id = SCOPE, where = { minutes = { gt = 10 } } } },
                where = { field = "id", op = "in", value = { first, second, excluded } },
                group_by = "state", limit = 1,
            }
            local page = steps.call(board, "query", request)
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, first)
            test.eq(page.groups[1].count, 2)
            request.after = assert(page.after)
            local next_page = steps.call(board, "query", request)
            test.eq(#next_page.items, 1)
            test.eq(next_page.items[1].id, second)
            test.eq(steps.call(board, "count", { scopes = request.scopes, where = request.where }).total, 2)
        end)

        test.it("filters by the active attachment even while retired totals still exist", function()
            local admin, board, attachment = setup()
            local old = steps.create(board, "task")
            local live = steps.create(board, "task")
            local db = assert(sql.get("app:db"))
            assert(db:execute([[INSERT INTO kickside_work_time_total
                (attachment_id, board_id, item_id, minutes, entry_count, over_estimate)
                VALUES ($1, $2, $3, 80, 1, 1), ($4, $2, $5, 10, 1, 1)]],
                { "retired-time-attachment", board.id, old, attachment, live }))
            db:release()

            for _, predicate in ipairs({ { minutes = { gt = 0 } }, { over_estimate = { eq = 1 } } }) do
                local request = { scopes = { { id = SCOPE, where = predicate } } }
                local result = steps.call(board, "query", request)
                test.eq(#result.items, 1)
                test.eq(result.items[1].id, live)
                test.eq(steps.call(board, "count", request).total, 1)
            end
        end)

        test.it("uses an indexed Time membership probe for a one-item Work page", function()
            local _, board, attachment = setup()
            local item = steps.create(board, "task")
            local db = assert(sql.get("app:db"))
            assert(db:execute([[WITH RECURSIVE numbers(n) AS (VALUES (1) UNION ALL SELECT n+1 FROM numbers WHERE n < 10000),
                seed(attachment, board, live_item) AS (VALUES ($1, $2, $3))
                INSERT INTO kickside_work_time_total (attachment_id, board_id, item_id, minutes, entry_count, over_estimate)
                SELECT attachment, board, 'scope-plan-' || n, 10, 1, 1 FROM numbers CROSS JOIN seed
                UNION ALL SELECT attachment, board, live_item, 10, 1, 1 FROM seed]], { attachment, board.id, item }))
            assert(db:execute("ANALYZE kickside_work_time_total", {}))
            local postgres = db:type() == sql.type.POSTGRES
            local explain = postgres and "EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) " or "EXPLAIN QUERY PLAN "
            for _, predicate in ipairs({ { minutes = { gt = 0 } }, { over_estimate = { eq = 1 } } }) do
                local plan = steps.call(board, "explain", { limit = 1, scopes = { { id = SCOPE, where = predicate } } }).plan
                local rows = assert(db:query(explain .. plan.statement, plan.args))
                local details = {}
                for _, row in ipairs(rows) do details[#details + 1] = postgres and row["QUERY PLAN"] or row.detail end
                local output = table.concat(details, "\n")
                if postgres then
                    test.not_nil(output:find("kickside_work_time_total_pkey", 1, true), output)
                    test.not_nil(output:match("Index Cond: [^\n]+attachment_id = [^\n]+item_id = "), output)
                else
                    test.is_nil(output:find("LIST SUBQUERY", 1, true), output)
                    test.not_nil(output:match("SEARCH t .-attachment_id=%? AND item_id=%?"), output)
                end
            end
            db:release()
        end)

        test.it("returns direct and subtree minutes and current estimate fields through the router", function()
            local admin, board = setup()
            local root = steps.create(board, "task", { [ORIGINAL] = 20, [REMAINING] = 0 })
            local child = steps.create(board, "task", nil, root)
            local leaf = steps.create(board, "task", nil, child)
            local elsewhere = steps.create(board, "task")
            create(admin, board, root, "root", 10)
            create(admin, board, leaf, "leaf", 30)
            create(admin, board, elsewhere, "elsewhere", 90)

            local summary = ok(admin.http("POST", path(board, "summary"), { items = { root, leaf, root } }))
            test.eq(#summary.items, 2)
            test.eq(summary.items[1].item, root)
            test.eq(summary.items[1].minutes, 10)
            test.eq(summary.items[1].original_minutes, 20)
            test.eq(summary.items[1].remaining_minutes, 0)
            test.is_false(summary.items[1].over_estimate)

            local totals = ok(admin.http("POST", path(board, "totals"), { item = root }))
            test.eq(totals.direct_minutes, 10)
            test.eq(totals.subtree_minutes, 40)
            test.eq(totals.coverage, "complete")
            test.eq(steps.one(board, { op = "parent", item = child, parent = elsewhere }).status, "applied")
            test.eq(ok(admin.http("POST", path(board, "totals"), { item = root })).subtree_minutes, 10)
            test.eq(ok(admin.http("POST", path(board, "totals"), { item = elsewhere })).subtree_minutes, 120)
            test.eq(steps.one(board, { op = "delete", item = leaf }).status, "applied")
            test.eq(ok(admin.http("POST", path(board, "totals"), { item = elsewhere })).subtree_minutes, 90)
            test.eq(steps.one(board, { op = "restore", item = leaf }).status, "applied")
            test.eq(ok(admin.http("POST", path(board, "totals"), { item = elsewhere })).subtree_minutes, 120)
        end)

        test.it("pages complete person-week groups when their combined week exceeds the read budget", function()
            local admin, board, attachment = setup()
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local item = steps.create(board, "task")
            create(admin, board, item, "one", 10)
            assert(admin.call("grant", { subject_id = member.id, mask = 3 }, attachment))
            create(member, board, item, "two", 20)
            local db = assert(sql.get("app:db"))
            assert(db:execute([[WITH RECURSIVE numbers(n) AS (VALUES (1) UNION ALL SELECT n+1 FROM numbers WHERE n < 2050),
                seed(attachment, first_person, second_person, day) AS (VALUES ($1, $2, $3, $4))
                INSERT INTO kickside_work_time_daily
                (attachment_id, item_id, person_id, work_date, minutes, entry_count)
                SELECT attachment, 'no-live-item-' || n, first_person, day, 1, 1 FROM numbers CROSS JOIN seed
                UNION ALL SELECT attachment, 'no-live-item-' || n, second_person, day, 1, 1 FROM numbers CROSS JOIN seed]],
                { attachment, admin.id, member.id, date() }))
            db:release()
            local request = { from = date(), to = date(), group_by = "person_week", limit = 1 }
            local first = ok(admin.http("POST", path(board, "totals"), request))
            test.eq(#first.groups, 1)
            request.cursor = assert(first.cursor)
            local second = ok(admin.http("POST", path(board, "totals"), request))
            test.eq(#second.groups, 1)
            test.is_nil(second.cursor)
            test.is_true(first.groups[1].person < second.groups[1].person)
            test.eq(first.groups[1].minutes + second.groups[1].minutes, 30)
        end)

        test.it("returns the same grouped rows in the report and CSV and binds list cursors to selectors", function()
            local admin, board = setup()
            local item = steps.create(board, "task")
            local first = create(admin, board, item, "first", 5)
            local second = create(admin, board, item, "second", 10)
            local reports = ok(admin.http("POST", path(board, "totals"), {
                from = date(), to = date(), group_by = "board",
            }))
            test.eq(reports.groups[1].entry_count, 2)
            test.eq(reports.groups[1].minutes, 15)
            local csv = admin.http("GET", path(board, "export.csv?group_by=board&from=" .. date() .. "&to=" .. date()))
            test.eq(csv.status, 200, csv.raw)
            test.is_true(csv.raw:find('"2","15"', 1, true) ~= nil)

            local prefix = path(board, "worklogs?item=" .. item .. "&limit=1")
            local list = ok(admin.http("GET", prefix))
            test.eq(list.entries[1].id, first.id)
            test.eq(list.entries[1].person_name, "Work test user")
            local after = list.cursor:gsub("([^%w])", function(ch) return string.format("%%%02X", string.byte(ch)) end)
            local page = ok(admin.http("GET", prefix .. "&cursor=" .. after))
            test.eq(page.entries[1].id, second.id)
            local refused = admin.http("GET", prefix .. "&person=unknown&cursor=" .. after)
            test.eq(refused.status, 400, refused.raw)
        end)
        test.it("pages worklogs newest first by date and entry ID and binds the cursor to that order", function()
            local admin, board = setup()
            local item = steps.create(board, "task")
            local older = ok(admin.http("POST", path(board, "worklogs"), {
                item = item, key = "older", minutes = 10, work_date = date(-1),
            }))
            local first = create(admin, board, item, "first", 10)
            local second = create(admin, board, item, "second", 10)
            local lower, higher = first.id, second.id
            if lower > higher then lower, higher = higher, lower end
            local prefix = path(board, "worklogs?item=" .. item)
            local function after(cursor)
                return "&cursor=" .. cursor:gsub("([^%w])", function(ch)
                    return string.format("%%%02X", string.byte(ch))
                end)
            end
            local oldest = ok(admin.http("GET", prefix .. "&limit=1"))
            test.eq(oldest.entries[1].id, older.id)
            local next_oldest = ok(admin.http("GET", prefix .. "&sort=oldest&limit=1" .. after(oldest.cursor)))
            test.eq(next_oldest.entries[1].id, lower)
            local newest = prefix .. "&sort=newest&limit=1"
            local page = ok(admin.http("GET", newest))
            test.eq(page.entries[1].id, higher)
            local refused = admin.http("GET", prefix .. "&sort=oldest" .. after(page.cursor))
            test.eq(refused.status, 400, refused.raw)
            page = ok(admin.http("GET", newest .. after(page.cursor)))
            test.eq(page.entries[1].id, lower)
            page = ok(admin.http("GET", newest .. after(page.cursor)))
            test.eq(page.entries[1].id, older.id)
            test.is_nil(page.cursor)
        end)
        test.it("keeps item totals shared and enforces item and person access across lists, groups, CSV and scopes", function()
            local admin, board, attachment = setup(true, "self")
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local root = steps.create(board, "task", { [ORIGINAL] = 10 })
            local hidden = steps.create(board, "task", { level = "private" }, root)
            create(admin, board, root, "admin", 8)
            assert(admin.call("grant", { subject_id = member.id, mask = 3 }, attachment))
            create(member, board, root, "member", 12)
            create(admin, board, hidden, "hidden", 60)

            local direct = ok(member.http("POST", path(board, "totals"), { item = root }))
            test.eq(direct.direct_minutes, 20)
            test.eq(direct.subtree, "unavailable")
            test.is_nil(direct.subtree_minutes)
            local summary = ok(member.http("POST", path(board, "summary"), { items = { root, hidden } }))
            test.eq(#summary.items, 1)
            test.eq(summary.items[1].item, root)
            test.is_true(summary.items[1].over_estimate)

            local list = ok(member.http("GET", path(board, "worklogs?item=" .. root)))
            test.eq(#list.entries, 1)
            test.eq(list.entries[1].person, member.id)
            test.eq(#ok(admin.http("GET", path(board, "worklogs?item=" .. root))).entries, 2)
            local denied = member.http("GET", path(board, "worklogs?item=" .. root .. "&person=" .. admin.id))
            test.eq(denied.status, 403, denied.raw)
            local hidden_log = member.http("GET", path(board, "worklogs?item=" .. hidden))
            test.eq(hidden_log.status, 404, hidden_log.raw)

            local report = ok(member.http("POST", path(board, "totals"), { from = date(-7), to = date(), group_by = "person_week" }))
            test.eq(#report.groups, 1)
            test.eq(report.groups[1].minutes, 12)
            test.eq(report.groups[1].person, member.id)
            test.eq(assert(time.parse("2006-01-02", report.groups[1].week)):format("Mon"), "Mon")
            local csv = member.http("GET", path(board, "export.csv?group_by=person_week&from=" .. date(-7) .. "&to=" .. date()))
            test.eq(csv.status, 200, csv.raw)
            test.is_true(csv.raw:find('"1","12"', 1, true) ~= nil)
            test.is_true(csv.raw:find(admin.id, 1, true) == nil)

            local scoped_rows = assert(member.call("query", {
                scopes = { { id = SCOPE, where = { minutes = { gt = 0 } } } },
            }, board.id))
            test.eq(#scoped_rows.items, 1)
            test.eq(scoped_rows.items[1].id, root)
        end)

        test.it("excludes hidden worklogs from board-wide reports even when other authors are visible", function()
            local admin, board = setup(true, "all")
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local root = steps.create(board, "task")
            local hidden = steps.create(board, "task", { level = "private" }, root)
            local child = steps.create(board, "task", nil, root)
            create(admin, board, hidden, "private", 60)
            local visible = create(admin, board, child, "public", 15)

            local list = ok(member.http("GET", path(board, "worklogs?person=" .. admin.id
                .. "&from=" .. date() .. "&to=" .. date())))
            test.eq(#list.entries, 1)
            test.eq(list.entries[1].id, visible.id)
            local summary = ok(member.http("POST", path(board, "summary"), { items = { hidden, child } }))
            test.eq(#summary.items, 1)
            test.eq(summary.items[1].item, child)
            local subtree = ok(member.http("POST", path(board, "totals"), { item = root }))
            test.eq(subtree.direct_minutes, 0)
            test.eq(subtree.subtree, "unavailable")
            test.is_nil(subtree.subtree_minutes)
            local report = ok(member.http("POST", path(board, "totals"), {
                from = date(), to = date(), group_by = "board", person = admin.id,
            }))
            test.eq(report.groups[1].minutes, 15)
            local csv = member.http("GET", path(board, "export.csv?group_by=board&from=" .. date() .. "&to=" .. date()))
            test.eq(csv.status, 200, csv.raw)
            test.not_nil(csv.raw:find('"1","15"', 1, true), csv.raw)
        end)
    end)
end) }
