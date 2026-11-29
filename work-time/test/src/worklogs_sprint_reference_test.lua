-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local ctx = require("ctx")
local json = require("json")
local sql = require("sql")
local time = require("time")
local board_client = require("board_client")
local fixture = require("fixture")
local index_rows = require("index_rows")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local M = {}
local TIME = "kickside.work.time:plugin"
local PLANNING = "kickside.work.planning:plugin"

-- Planning's optional resolver makes an authenticated Work read on a separate
-- call frame, the same connection boundary used by the installed capability.
function M.resolve(request)
    local context, context_err = board_client.call("plugin_context", { board_id = request.board_id, plugin = PLANNING })
    if context_err and context_err:kind() == errors.NOT_FOUND and (context_err:details() or {}).code == "plugin_inactive" then
        return table.create(0, 1)
    end
    if not context then return nil, context_err end
    local result, err = board_client.call("get", { board_id = request.board_id, item = { id = request.item } })
    if err then return nil, err end
    local membership = result.item.values.planning_sprint
    return { sprint_id = request.sprint_id or (membership and membership.item) }
end

local function rebuild(board_id, as_of, generation, through)
    local db = assert(sql.get("app:db"))
    local tx = assert(db:begin())
    assert(tx:execute([[INSERT INTO kickside_work_job (board_id, job_id, job_type, key, status)
        VALUES ($1, 'time-sprint-report-rebuild', 'reindex', $2, 'pending')]],
        { board_id, json.encode({ generation = generation, after = "", fields = { "time_original_minutes" } }) }))
    assert(index_rows.backfill(tx, db:type(), board_id, 500, 100))
    local job = assert(tx:query("SELECT key FROM kickside_work_job WHERE board_id = $1 AND job_type = 'reindex'", { board_id }))[1]
    assert(json.decode(job.key).after >= through)
    local board = assert(tx:query("SELECT applied_seq FROM kickside_work_board WHERE board_id = $1", { board_id }))[1]
    assert(tonumber(board.applied_seq) == as_of)
    assert(tx:commit())
    db:release()
end

function M.report(request)
    local context, context_err = board_client.call("plugin_context", { board_id = request.board_id, plugin = PLANNING })
    if context_err and context_err:kind() == errors.NOT_FOUND and (context_err:details() or {}).code == "plugin_inactive" then
        return { available = false }
    end
    if not context then return nil, context_err end
    local result, err = board_client.call("query", {
        board_id = request.board_id, limit = math.min(request.limit, 50),
        where = { field = "planning_sprint", op = "eq", value = { board = request.board_id, item = request.sprint_id } },
    })
    if err then return nil, err end
    local items = {}
    for _, item in ipairs(result.items) do items[#items + 1] = item.id end
    local sprint, sprint_err = board_client.call("get", { board_id = request.board_id, item = { id = request.sprint_id } })
    if sprint_err then return nil, sprint_err end
    -- Interleave after Planning's reads and before Time acquires its report snapshot.
    local change = ctx.get("time_sprint_report_interleave")
    if change == "rebuild" then
        rebuild(request.board_id, result.as_of, result.generation, items[1])
    elseif change == "membership" then
        local written, write_err = board_client.call("apply", { board_id = request.board_id, key = "interleaved-membership",
            mode = "atomic", ops = { { op = "set", item = items[1], clear = { "planning_sprint" } } } })
        assert(written, steps.detail(write_err))
        test.eq(written.outcomes[1].status, "applied")
    end
    local points = sprint.item.values.planning_name == "Points"
    return { available = true, items = items, as_of = result.as_of, coverage = result.after and "limited" or "complete",
        unit = points and "points" or "minutes", points_field = points and "story_points" or nil }
end

local function invoke(session, action, request)
    local future = assert(session.executor:async("app:work_call", { op = "time." .. action, request = request }))
    local timeout = time.after("5s")
    local response = future:response()
    local done = channel.select({ response:case_receive(), timeout:case_receive() })
    if done.channel == timeout then future:cancel() end
    test.eq(done.channel, response, "Planning's Work read must finish while the Time mutation is in flight")
    local result, err = future:result()
    assert(result and not err, steps.detail(err))
    return assert(result:data())
end

local function setup(entry_visibility, points)
    local admin = scoped.admin()
    local board = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "kickside.work.planning:pack")
    local declaration = { plugins = { { use = TIME }, { use = PLANNING } } }
    if points then
        declaration.fields = { { code = "story_points", form = "dec", index = "number", config = { scale = 1 } } }
        declaration.item_types = { { id = "issue", process = "planning_issue",
            fields = { "title", "planning_sprint", "planning_milestone", "story_points" } } }
    end
    local reply = admin.http("POST", "/" .. board.id .. "/apply_schema", {
        declaration = declaration,
        plugin_configs = { [TIME] = { item_types = { "issue" }, entry_visibility = entry_visibility } },
    })
    test.eq(reply.status, 200, reply.raw)
    steps.wait_for(board.id, "Time attachment ready", function()
        local plugin = steps.call(board, "plugin_context", { plugin = TIME })
        return plugin.lifecycle.state == "ready"
    end)
    local now = time.now():utc()
    local sprint = steps.create(board, "sprint", { planning_name = points and "Points" or "Current",
        planning_start = now:add(-48 * time.HOUR):format("2006-01-02"),
        planning_end = now:add(48 * time.HOUR):format("2006-01-02"),
    })
    test.eq(steps.one(board, { op = "transition", item = sprint, transition = "start" }).status, "applied")
    return admin, board, sprint, now
end

local function interleaved_totals(change)
    local admin, board, sprint, now = setup("all")
    local day = now:format("2006-01-02")
    local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint },
        time_original_minutes = 60 })
    invoke(admin, "create", { board_id = board.id, item = item, key = "interleaved-report", minutes = 20, work_date = day })
    return admin.executor:with_context({ time_sprint_report_interleave = change }):call("app:work_call", {
        op = "time.totals", board_id = board.id, request = { sprint = sprint, group_by = "sprint", from = day, to = day },
    })
end

M.run = test.run_cases(function()
    test.describe("Worklog sprint attribution", function()
        test.it("keeps consumer permissions out of the optional capability provider scopes", function()
            local security = require("security")
            local actor = assert(security.new_actor("system:work-time-test.unrelated", {}))
            for _, capability in ipairs({
                { group = "kickside.work.planning.security:sprint_reference_providers",
                    definition = "kickside.work.planning:sprint_reference", method = "resolve" },
                { group = "kickside.work.time.security:estimate_fields_providers",
                    definition = "kickside.work.time:estimate_fields", method = "fields" },
            }) do
                local scope = assert(security.named_scope(capability.group))
                test.neq("allow", scope:evaluate(actor, "contract.get", capability.definition), capability.definition)
                test.neq("allow", scope:evaluate(actor, "contract.call", capability.method), capability.method)
            end
        end)

        test.it("resolves the caller's Work item before a create or date edit holds SQLite's writer", function()
            local admin, board, sprint, now = setup("all")
            local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint } })
            local created = invoke(admin, "create", { board_id = board.id, item = item, key = "combined",
                minutes = 1, work_date = now:format("2006-01-02") })
            invoke(admin, "edit", { board_id = board.id, id = created.id, expected_version = 1,
                work_date = now:add(-24 * time.HOUR):format("2006-01-02") })
            local db = assert(sql.get("app:db"))
            local rows, err = db:query("SELECT sprint_id, version FROM kickside_work_time_worklog WHERE board_id = $1", { board.id })
            db:release()
            assert(rows and not err, steps.detail(err))
            test.eq(rows[1].sprint_id, sprint)
            test.eq(tonumber(rows[1].version), 2)
        end)

        test.it("returns personal sprint actuals under self-only entry visibility", function()
            local admin, board, sprint, now = setup("self")
            local member = scoped.member()
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local attachment = steps.call(board, "plugin_context", { plugin = "kickside.work.time:plugin" }).attachment_id
            assert(admin.call("grant", { subject_id = member.id, mask = 3 }, attachment))
            local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint },
                time_original_minutes = 60 })
            local day = now:format("2006-01-02")
            invoke(admin, "create", { board_id = board.id, item = item, key = "other", minutes = 20, work_date = day })
            invoke(member, "create", { board_id = board.id, item = item, key = "self", minutes = 15, work_date = day })
            local route = "/" .. board.id .. "/time/"
            local response = member.http("POST", route .. "totals", { group_by = "sprint", sprint = sprint, from = day, to = day })
            test.eq(response.status, 200, response.raw)
            local group = response.body.data.groups[1]
            test.eq(group.person, member.id)
            test.eq(group.sprint, sprint)
            test.eq(group.minutes, 15)
            test.eq(group.entry_count, 1)
            test.is_nil(group.original_minutes)
            test.is_nil(group.points)
            local csv = member.http("GET", route .. "export.csv?group_by=sprint&sprint=" .. sprint .. "&from=" .. day .. "&to=" .. day)
            test.eq(csv.status, 200, csv.raw)
            test.is_true(csv.raw:find('"1","15"', 1, true) ~= nil)
        end)

        test.it("compares sprint actuals with current estimates after rollover", function()
            local admin, board, sprint, now = setup("all")
            local day = now:format("2006-01-02")
            local assigned = { board = board.id, item = sprint }
            local moved = steps.create(board, "issue", { planning_sprint = assigned, time_original_minutes = 60 })
            steps.create(board, "issue", { planning_sprint = assigned, time_original_minutes = 20 })
            invoke(admin, "create", { board_id = board.id, item = moved, key = "rolled", minutes = 30, work_date = day })
            local request = { group_by = "sprint", sprint = sprint, from = day, to = day }
            local route = "/" .. board.id .. "/time/totals"
            local before = admin.http("POST", route, request)
            test.eq(before.status, 200, before.raw)
            test.eq(before.body.data.groups[1].original_minutes, 80)
            test.eq(before.body.data.groups[1].minutes, 30)

            local next_sprint = steps.create(board, "sprint", { planning_name = "Next" })
            local preview = admin.http("POST", "/api/work/sprints/plan_close", {
                board_id = board.id, sprint_id = sprint, rollover_id = next_sprint,
            })
            test.eq(preview.status, 200, preview.raw)
            local plan = preview.body.data
            local closed = admin.http("POST", "/api/work/sprints/close", {
                key = "time-report-rollover", snapshot = plan.snapshot, token = plan.token,
            })
            test.eq(closed.status, 200, closed.raw)
            test.eq(steps.one(board, { op = "set", item = moved, values = { time_original_minutes = 45 } }).status, "applied")
            local after = admin.http("POST", route, request)
            test.eq(after.status, 200, after.raw)
            local group = after.body.data.groups[1]
            test.eq(group.original_minutes, 45)
            test.eq(group.minutes, 30)
            test.eq(group.entry_count, 1)
        end)

        test.it("reports sprint totals across a committed estimate-index backfill", function()
            local report, err = interleaved_totals("rebuild")
            assert(report, steps.detail(err))
            local group = report.groups[1]
            test.eq(group.minutes, 20)
            test.eq(group.original_minutes, 60)
            test.eq(group.entry_count, 1)
        end)

        test.it("refuses sprint totals across a committed membership change", function()
            local report, err = interleaved_totals("membership")
            test.is_nil(report)
            test.eq(assert(err):details().code, "planning_snapshot_changed")
        end)

        test.it("keeps decimal story points and actual minutes in separate columns", function()
            local admin, board, sprint, now = setup("all", true)
            local day = now:format("2006-01-02")
            local assigned = { board = board.id, item = sprint }
            local item = steps.create(board, "issue", { planning_sprint = assigned,
                time_original_minutes = 100, story_points = "5.5" })
            steps.create(board, "issue", { planning_sprint = assigned, story_points = "2" })
            invoke(admin, "create", { board_id = board.id, item = item, key = "points", minutes = 30, work_date = day })
            local route = "/" .. board.id .. "/time/"
            local response = admin.http("POST", route .. "totals", { group_by = "sprint", sprint = sprint, from = day, to = day })
            test.eq(response.status, 200, response.raw)
            local group = response.body.data.groups[1]
            test.eq(group.points, 7.5)
            test.eq(group.minutes, 30)
            test.is_nil(group.original_minutes)
            local csv = admin.http("GET", route .. "export.csv?group_by=sprint&sprint=" .. sprint .. "&from=" .. day .. "&to=" .. day)
            test.eq(csv.status, 200, csv.raw)
            test.is_true(csv.raw:find('"1","30","","7.5"', 1, true) ~= nil)
        end)
    end)
end)

return M
