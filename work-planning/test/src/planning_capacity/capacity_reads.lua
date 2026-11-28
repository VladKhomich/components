-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local database = require("database")
local funcs = require("funcs")
local security = require("security")

local PLUGIN = "kickside.work.planning:plugin"
local PACK = "kickside.work.planning:pack"
local PROJECTION = "kickside.work.planning:capacity_lifecycle"

local function report(caller, method, input)
    local policy = assert(security.policy("app:capacity_test_call"))
    local executor = funcs.new():with_actor(caller.actor):with_scope(caller.scope:with(policy))
    return executor:call("app:capacity_report_call", { method = method, input = input })
end

local function board(caller)
    local h = scoped.board(caller, {
        key_prefix = fixture.fresh_prefix(),
        fields = {
            { code = "title", form = "text" },
            { code = "assignee", type = "principal", index = "key" },
            { code = "estimate", form = "int", index = "number" },
            { code = "visibility_level", form = "text", index = "key" },
        },
        item_types = {
            { id = "task", process = "delivery", fields = { "title", "assignee", "estimate", "visibility_level" } },
        },
        processes = { { id = "delivery", initial = "open", states = {
            { id = "open", category = "started" }, { id = "done", category = "completed" },
            { id = "canceled", category = "canceled" },
        }, transitions = {
            { id = "finish", from = { "open" }, to = "done" }, { id = "cancel", from = { "open" }, to = "canceled" },
        } } },
        visibility = { field = "visibility_level", bypass = "admin", levels = { { id = "private", holders = {} } } },
    })
    assert(h.call("pack_apply", { pack = PACK, expected_generation = 1, key = "planning",
        plugin_configs = { [PLUGIN] = { issue_types = { "task" }, points_field = "estimate" } } }))
    return h
end

local function attachment(h)
    for _, plugin in ipairs(assert(h.call("get_schema", {})).plugins) do
        if plugin.plugin == PLUGIN then return assert(plugin.attachment_id) end
    end
    error("Planning is not active")
end

local function capacity(h, sprint, unit)
    local db = assert(database.open())
    local id = attachment(h)
    assert(db:execute([[INSERT INTO kickside_work_planning_capacity_sprint (attachment_id, board_id, sprint_id, unit, version)
        VALUES ($1,$2,$3,$4,1)]], { id, h.id, sprint, unit }))
    for _, row in ipairs({ { person = "alice", amount = 8 }, { person = "bob", amount = 0 } }) do
        assert(db:execute([[INSERT INTO kickside_work_planning_capacity (attachment_id, sprint_id, person, amount)
            VALUES ($1,$2,$3,$4)]], { id, sprint, row.person, row.amount }))
    end
    assert(db:release())
    return id
end

local function count_capacity(id)
    local db = assert(database.open())
    local rows = assert(db:query("SELECT person FROM kickside_work_planning_capacity WHERE attachment_id = $1", { id }))
    assert(db:release())
    return #rows
end

local function task(h, sprint, person, estimate, visibility)
    return steps.create(h, "task", { title = "Task", planning_sprint = sprint and { board = h.id, item = sprint },
        assignee = person and { kind = "user", id = person }, estimate = estimate, visibility_level = visibility })
end

local function caught_up(h): integer
    local target = steps.call(h, "plugin_context", { plugin = PLUGIN }).as_of
    local result = steps.call(h, "contract_request", {
        contract = "kickside.core:threads", method = "catch_up_projection",
        value = { thread_id = h.id, kind = PROJECTION, projection_key = "kickside.work.plugin:" .. PLUGIN,
            target_seq = target, max_ticks = 40 },
    })
    test.is_true(result.done)
    local cursor = steps.call(h, "plugin_context", { plugin = PLUGIN }).projections[PROJECTION]
    test.is_false(cursor.bootstrapping)
    test.is_true(cursor.last_seq >= target)
    return result.ticks
end

local function define()
    test.describe("Planning capacity reads", function()
        test.it("observes an already committed capacity projection target without a wake", function()
            local h = board(scoped.admin())
            steps.create(h, "sprint", { planning_name = "Sprint" })
            local context = steps.call(h, "plugin_context", { plugin = PLUGIN })
            local result = steps.call(h, "contract_request", {
                contract = "kickside.core:threads", method = "catch_up_projection",
                value = { thread_id = h.id, kind = PROJECTION,
                    projection_key = "kickside.work.plugin:" .. PLUGIN, target_seq = context.as_of, max_ticks = 40 },
            })
            test.is_true(result.done)
            test.eq(caught_up(h), 0)
        end)
        test.it("reads a committed attachment before waiting for a Planning job notice", function()
            local h = board(scoped.admin())
            local id = attachment(h)
            local reads = 0
            steps.wait_for(h.id, "an already registered Planning attachment", function(): boolean
                reads = reads + 1
                return attachment(h) == id
            end)
            test.eq(reads, 1)
        end)
        test.it("groups authorized sprint points and keeps zero, unset and unassigned capacity distinct", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = board(admin)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            capacity(h, sprint, "points")
            task(h, sprint, "alice", 3)
            task(h, sprint, "alice")
            task(h, sprint, "alice", 99, "private")
            task(h, nil, "alice", 199)
            task(h, sprint, "charlie", 2)
            task(h, sprint, nil, 5)
            local done = task(h, sprint, "alice", 4)
            test.eq(steps.one(h, { op = "transition", item = done, transition = "finish" }).status, "applied")
            local canceled = task(h, sprint, "alice", 999)
            test.eq(steps.one(h, { op = "transition", item = canceled, transition = "cancel" }).status, "applied")

            local request = { board_id = h.id, sprint_id = sprint }
            local result, err = report(member, "check_capacity", request)
            assert(result, steps.detail(err))
            test.eq(result.unit, "points")
            test.eq(result.version, 1)
            test.is_true(result.caller_visible)
            test.is_false(result.incomplete)
            test.eq(result.total.load, 14)
            test.eq(result.total.items, 5)
            test.eq(result.total.capacity, 8)
            test.eq(result.total.missing_estimates, 1)
            test.eq(result.unassigned.load, 5)
            test.eq(result.rows[1].person, "alice")
            test.eq(result.rows[1].load, 7)
            test.eq(result.rows[1].capacity, 8)
            test.eq(result.rows[2].person, "bob")
            test.eq(result.rows[2].capacity, 0)
            test.eq(result.rows[3].person, "charlie")
            test.is_nil(result.rows[3].capacity)

            local workload = assert(report(member, "workload", request))
            test.eq(workload.total.load, 10)
            test.eq(workload.total.items, 4)
            test.eq(workload.rows[1].load, 3)
            local policy = assert(security.policy("app:capacity_test_call"))
            local executor = funcs.new():with_actor(member.actor):with_scope(member.scope:with(policy))
            local partial = assert(executor:call("app:capacity_budget_report", {
                board_id = h.id, sprint_id = sprint, budget = { rows = 1 },
            }))
            test.is_true(partial.incomplete)
        end)

        test.it("requires the sprint on the active board and hides capacity in trash", function()
            local admin = scoped.admin()
            local h, other = board(admin), board(admin)
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            capacity(h, sprint, "minutes")
            local request = { board_id = h.id, sprint_id = sprint }
            local available, estimate_err = report(admin, "check_capacity", request)
            test.is_nil(estimate_err)
            assert(available)
            test.eq(available.unit, "minutes")
            test.is_false(available.estimates_available)
            test.eq(available.total.capacity, 8)
            for _, caller in ipairs({ scoped.member(), scoped.outsider() }) do
                local denied, err = report(caller, "check_capacity", request)
                test.is_nil(denied)
                test.not_nil(err)
            end
            local wrong_board, wrong_err = report(admin, "check_capacity", { board_id = other.id, sprint_id = sprint })
            test.is_nil(wrong_board)
            test.not_nil(wrong_err)
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            local deleted, deleted_err = report(admin, "check_capacity", request)
            test.is_nil(deleted)
            test.not_nil(deleted_err)
            test.eq(steps.one(h, { op = "restore", item = sprint }).status, "applied")
            test.eq(assert(report(admin, "check_capacity", request)).total.capacity, 8)
        end)

        test.it("stores capacity outside Work fields and refuses invalid capacity rows", function()
            local admin = scoped.admin()
            local h = board(admin)
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            local outcome = steps.one(h, { op = "set", item = sprint, values = { planning_capacity = {
                unit = "points", rows = { { person = "alice", amount = 15 } },
            } } })
            test.eq(outcome.status, "invalid")
            local db = assert(database.open())
            local insert = [[INSERT INTO kickside_work_planning_capacity (attachment_id, sprint_id, person, amount)
                VALUES ($1,$2,$3,$4)]]
            for _, row in ipairs({ { "alice", 3 }, { "charlie", -1 } }) do
                local _, err = db:execute(insert, { id, sprint, row[1], row[2] })
                test.not_nil(err)
            end
            assert(db:release())
            test.eq(count_capacity(id), 2)

            local caller = scoped.member()
            assert(h.call("grant", { subject_id = caller.id, mask = 1 }))
            steps.wait_for("Planning attachment registration", function() return admin.call("get_meta", {}, id) ~= nil end)
            local executor = funcs.new():with_actor(caller.actor):with_scope(caller.scope):with_context({ component_id = id })
            local deleted, err = executor:call("kickside.work.planning.binding:delete_attachment", {})
            test.is_nil(deleted)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            test.eq(count_capacity(id), 2)
        end)

        test.it("retires a purged sprint before Work removes its tombstone", function()
            local admin = scoped.admin()
            local h = board(admin)
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 0, tombstone_days = 30 } } }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            steps.retention_sweep(function()
                assert(h.call("settle", {}))
                return steps.count_rows("kickside_work_item", h.id, " AND life = 'purged'") == 1
            end)
            caught_up(h)
            test.eq(count_capacity(id), 0)
            test.eq(steps.count_rows("kickside_work_item", h.id, " AND life = 'purged'"), 1)
        end)

        test.it("retires capacity when its sprint moves to another board", function()
            local admin = scoped.admin()
            local source, target = board(admin), board(admin)
            local sprint = steps.create(source, "sprint", { planning_name = "Sprint" })
            local id = capacity(source, sprint, "points")
            local started = assert(source.call("move", { item = sprint, to_board = target.id, key = "move-capacity",
                map = { type = {}, state = {}, fields = {}, relations = {} } }))
            steps.wait_for("sprint move", function(): boolean
                local status = assert(source.call("move_status", { move_id = started.move_id }))
                assert(status.status ~= "failed", "sprint move failed")
                return status.status == "done"
            end)
            caught_up(source)
            test.eq(count_capacity(id), 0)
        end)

        test.it("keeps restorable capacity when the lifecycle feed resets", function()
            local h = board(scoped.admin())
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            caught_up(h)

            local db = assert(database.open())
            assert(db:execute("UPDATE kickside_work_board SET tombstone_floor_seq = applied_seq + 1 WHERE board_id = $1", { h.id }))
            assert(db:release())
            task(h, nil, nil, nil)
            caught_up(h)
            test.eq(count_capacity(id), 2)
        end)

        test.it("drains the deactivated attachment and starts a reactivation with unset capacity", function()
            local admin = scoped.admin()
            local h, other = scoped.board(admin), scoped.board(admin)
            local enabled = { declaration = { plugins = { { use = PLUGIN } } } }
            local disabled = { declaration = { plugins = {} } }
            assert(h.call("apply_schema", enabled))
            assert(other.call("apply_schema", enabled))
            local other_sprint = steps.create(other, "sprint", { planning_name = "Another sprint" })
            local other_id = capacity(other, other_sprint, "minutes")
            local refused, err = other.call("apply_schema", disabled)
            test.is_nil(refused)
            test.eq(assert(err):details().code, "migration_required")
            steps.wait_for("Planning attachment readiness", function()
                local plugin = assert(h.call("plugin_context", { plugin = PLUGIN }))
                local cursor = plugin.projections["kickside.work.planning:capacity_lifecycle"]
                return cursor and not cursor.bootstrapping and cursor.last_seq == plugin.as_of
            end)
            local id = capacity(h, other_sprint, "points")
            test.eq(count_capacity(id), 2)
            assert(h.call("apply_schema", disabled))
            steps.deleted(id, "deactivated Planning attachment deletion")
            test.eq(count_capacity(id), 0)
            test.eq(count_capacity(other_id), 2)
            assert(h.call("apply_schema", enabled))
            test.is_true(attachment(h) ~= id)
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local result = assert(report(admin, "check_capacity", { board_id = h.id, sprint_id = sprint }))
            test.is_nil(result.unit)
            test.is_nil(result.version)
            test.is_nil(result.total.capacity)
        end)

        test.it("maps indexed epic dates and the authorized progress sources", function()
            local admin = scoped.admin()
            local h = scoped.board(admin, {
                key_prefix = fixture.fresh_prefix(),
                fields = {
                    { code = "title", form = "text" },
                    { code = "due_date", form = "time", index = "key" },
                    { code = "progress", type = "rollup", form = "dec", of = "children", fn = "percent_done" },
                },
                item_types = { { id = "epic", process = "delivery", fields = { "title", "due_date", "progress" } } },
                processes = { { id = "delivery", initial = "open", states = { { id = "open", category = "started" } } } },
            })
            assert(h.call("pack_apply", { pack = PACK, expected_generation = 1, key = "planning",
                plugin_configs = { [PLUGIN] = { epic_types = { "epic" }, epic_due_field = "due_date" } } }))
            local fields = assert(report(admin, "roadmap", { board_id = h.id })).types
            test.eq(fields.epic.start, "planning_start")
            test.eq(fields.epic.finish, "due_date")
            test.eq(fields.epic.progress_field, "progress")
            test.eq(fields.milestone.finish, "planning_end")
            test.eq(fields.milestone.membership, "planning_milestone")
            test.is_nil(fields.issue)
        end)
    end)
end

return { run = test.run_cases(define) }
