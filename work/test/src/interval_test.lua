-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local row_checks = require("row_checks")
-- Value intervals: state and category always, declared fields on request; closed on change and delete, reopened on restore.
local test = require("test")
local json = require("json")
local uuid = require("uuid")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local board_fold = require("board_fold")
local fold_intervals = require("fold_intervals")
local storage = require("storage")

type Map = { [string]: unknown }

local function board(): fixture.Handle
    return fixture.board({ declaration = fixture.workflow(fixture.fresh_prefix()) })
end

local function person(id: string): Map
    return { kind = "user", id = id }
end

local function task(h: fixture.Handle): string
    return steps.create(h, "task", { title = "T", estimate = 3, assignee = person("u1") })
end

local function move(h: fixture.Handle, id: string, transition: string): Map
    local o = steps.one(h, { op = "transition", item = id, transition = transition })
    assert(o.status == "applied", json.encode(o))
    return o
end

-- periods lists the intervals of one field of an item as "value:open" or "value:closed".
local function periods(h: fixture.Handle, id: string, field: string): { string }
    local out = assert(h.call("list_history", { item = { id = id }, include = { "intervals" } }))
    local list: { string } = {}
    for _, p in ipairs(out.intervals) do
        if p.field == field then
            local value = type(p.value) == "string" and p.value or json.encode(p.value)
            list[#list + 1] = value .. ":" .. (p.ended_at and "closed" or "open")
        end
    end
    return list
end

local function define()
    test.describe("intervals", function()
        test.it("closes and opens independent migration intervals in storage batches", function()
            local writes = 0
            local recorder = {
                execute = function(_, _, _) writes = writes + 1; return { rows_affected = 1 }, nil end,
            }
            local tx = (recorder :: unknown) :: storage.Executor
            local batch: storage.FoldBatch = {
                per = 100, board_id = "board", cache = {}, dirty = {}, history = {}, rows = 0, written = {}, usage = {},
            }
            for i = 1, 12 do
                local err = fold_intervals.shift(tx, batch, "board", "item-" .. i, "state", i, "review",
                    "2026-11-30T12:00:00Z", "actor", "todo")
                test.is_nil(err)
            end
            test.is_nil(fold_intervals.flush(tx, batch))
            test.eq(writes, 2, "one statement closes the old intervals and one opens the new intervals")
        end)

        test.it("stores large text values in declared intervals", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].intervals = true
            local h = fixture.board({ declaration = declaration })
            local words = {}
            for i = 1, 300 do words[i] = uuid.v4() end
            local content = table.concat(words, " ")
            local item = steps.create(h, "task", { title = content })
            test.eq(assert(steps.get(h, item)).item.values.title, content)
            test.eq(steps.count_rows("kickside_work_interval", h.id), 3)
            test.eq(table.concat(periods(h, item, "title"), ","), content .. ":open")
            local match = assert(h.call("query", { where = { history = { field = "state", was = "open" } } }))
            test.eq(#match.items, 1)
            test.eq(match.items[1].id, item)
            local different = assert(h.call("query", { where = { history = { field = "state", was = "closed" } } }))
            test.eq(#different.items, 0)
        end)

        test.it("totals every retained period and pages the detail separately", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.processes = { {
                id = "delivery", initial = "open",
                states = { { id = "open", category = "unstarted" }, { id = "active", category = "started" },
                    { id = "done", category = "completed" } },
                transitions = { { id = "start", from = { "open" }, to = "active" },
                    { id = "reopen", from = { "active" }, to = "open" }, { id = "finish", from = { "open" }, to = "done" } },
            } }
            local h = fixture.board({ declaration = declaration })
            local id = steps.create(h, "task")
            local transitions: { Map } = {}
            for i = 1, 204 do
                transitions[i] = { op = "transition", item = id, transition = i % 2 == 1 and "start" or "reopen" }
            end
            steps.apply_batches(h, transitions)
            move(h, id, "finish")

            local result = assert(h.call("get_time_in_state", { item = { id = id } }))
            test.eq(#result.periods, 200)
            test.not_nil(result.after)
            local next_page = assert(h.call("get_time_in_state", { item = { id = id }, after = result.after }))
            test.eq(#next_page.periods, 6)
            test.is_nil(next_page.after)

            local totals: { [string]: integer } = { open = 0, active = 0 }
            local counts: { [string]: integer } = { open = 0, active = 0 }
            for _, page in ipairs({ result, next_page }) do
                for _, period in ipairs(page.periods) do
                    if period.ended_at then
                        local state = period.value :: string
                        totals[state] = assert(totals[state]) + (period.duration_ms :: integer)
                        counts[state] = assert(counts[state]) + 1
                    end
                end
            end
            test.eq(counts.open, 103)
            test.eq(counts.active, 102)
            test.is_true(assert(totals.open) + assert(totals.active) > 0)
            test.eq(next_page.periods[6].value, "done")
            test.is_nil(next_page.periods[6].ended_at)
            for _, state in ipairs({ "open", "active" }) do
                test.eq(result.totals[state], totals[state])
                test.eq(next_page.totals[state], totals[state])
            end
        end)
        test.it("opens a state and a category interval when an item is created", function()
            local h = board()
            local id = task(h)
            test.eq(table.concat(periods(h, id, "state"), ","), "todo:open")
            test.eq(table.concat(periods(h, id, "category"), ","), "unstarted:open")
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_interval WHERE board_id = $1", { h.id }), 2)
        end)

        test.it("closes the open interval and opens the next on a transition", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            move(h, id, "finish")
            test.eq(table.concat(periods(h, id, "state"), ","), "todo:closed,doing:closed,done:open")
            test.eq(table.concat(periods(h, id, "category"), ","), "unstarted:closed,started:closed,completed:open")
        end)

        test.it("keeps one category interval across states of the same category", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            steps.one(h, { op = "transition", item = id, transition = "to_review", values = { estimate = 5 } })
            test.eq(table.concat(periods(h, id, "state"), ","), "todo:closed,doing:closed,review:open")
            test.eq(table.concat(periods(h, id, "category"), ","), "unstarted:closed,started:open")
        end)

        test.it("records the values of fields declared intervals", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            test.eq(#periods(h, id, "finished"), 0)
            move(h, id, "finish")
            test.eq(#periods(h, id, "finished"), 1)
            test.eq(periods(h, id, "finished")[1]:sub(-5), ":open")
            move(h, id, "reopen")
            test.eq(periods(h, id, "finished")[1]:sub(-7), ":closed")
            test.eq(#periods(h, id, "finished"), 1)
        end)

        test.it("closes every open interval on delete and reopens them on restore", function()
            local h = board()
            local epic = steps.create(h, "epic", { title = "E" })
            local story = steps.create(h, "story", { title = "S", estimate = 2, assignee = person("u1") }, epic)
            move(h, story, "start")
            steps.one(h, { op = "delete", item = epic })
            for _, id in ipairs({ epic, story }) do
                for _, p in ipairs({ "state", "category" }) do
                    for _, period in ipairs(periods(h, id, p)) do test.is_true(period:sub(-7) == ":closed", id .. " " .. p .. " " .. period) end
                end
            end
            steps.one(h, { op = "restore", item = epic })
            test.eq(table.concat(periods(h, epic, "state"), ","), "open:closed,open:open")
            test.eq(table.concat(periods(h, story, "state"), ","), "todo:closed,doing:closed,doing:open")
            test.eq(table.concat(periods(h, story, "category"), ","), "unstarted:closed,started:closed,started:open")
        end)

        test.it("reopens the interval of a declared field on restore", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            move(h, id, "finish")
            steps.one(h, { op = "delete", item = id })
            test.eq(periods(h, id, "finished")[1]:sub(-7), ":closed")
            steps.one(h, { op = "restore", item = id })
            local list = periods(h, id, "finished")
            test.eq(#list, 2)
            test.eq(list[2]:sub(-5), ":open")
        end)

        test.it("writes change rows and intervals once when a projection batch is delivered again", function()
            local h = board()
            local epic = steps.create(h, "epic", { title = "E" })
            local story = steps.create(h, "story", { title = "S", estimate = 2, assignee = person("u1") }, epic)
            move(h, story, "start")
            move(h, story, "finish")
            steps.one(h, { op = "delete", item = epic })
            steps.one(h, { op = "restore", item = epic })
            local rows = assert(h.call("events", {})).events
            local changes, spans = row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }), row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_interval WHERE board_id = $1", { h.id })
            test.is_true(changes > 0 and spans > 0)
            local db = assert(database.open())
            local tx = assert(db:begin())
            local events = {}
            for _, r in ipairs(rows) do events[#events + 1] = { seq = r.seq, type = r.type, body = r.body } end
            local _, err = board_fold.fold(tx, db:type(), 100, h.id, events, math.tointeger(tonumber(rows[#rows].seq)) :: integer, 5000)
            test.is_nil(err)
            tx:commit()
            db:release()
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }), changes)
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_interval WHERE board_id = $1", { h.id }), spans)
        end)
    end)

    test.describe("time in state", function()
        test.it("totals the time an item held each state", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            local out = assert(h.call("get_time_in_state", { item = { id = id } }))
            test.eq(out.field, "state")
            test.eq(#out.periods, 2)
            test.eq(out.periods[1].value, "todo")
            test.not_nil(out.periods[1].ended_at)
            test.eq(out.periods[2].value, "doing")
            test.is_nil(out.periods[2].ended_at)
            test.is_true(out.periods[1].duration_ms >= 0)
            test.is_true(out.totals.todo >= 0)
            test.not_nil(out.totals.doing)
        end)

        test.it("reads categories and declared fields and refuses fields that record nothing", function()
            local h = board()
            local id = task(h)
            move(h, id, "start")
            move(h, id, "finish")
            local category = assert(h.call("get_time_in_state", { item = { id = id }, field = "category" }))
            test.eq(#category.periods, 3)
            local finished = assert(h.call("get_time_in_state", { item = { id = id }, field = "finished" }))
            test.eq(#finished.periods, 1)
            local _, err = h.call("get_time_in_state", { item = { id = id }, field = "title" })
            test.eq(err:kind(), errors.INVALID)
            local _, missing = h.call("get_time_in_state", { item = { id = "nope" } })
            test.eq(missing:kind(), errors.NOT_FOUND)
        end)

        test.it("needs read access", function()
            local h = board()
            local id = task(h)
            local outsider = fixture.user(h)
            local _, err = outsider("get_time_in_state", { item = { id = id } })
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end

return { run = test.run_cases(define) }
