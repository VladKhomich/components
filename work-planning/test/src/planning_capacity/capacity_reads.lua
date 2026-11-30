-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local capacity_repo = require("capacity_repo")
local planning_db = require("planning_db")

local PLUGIN = "kickside.work.planning:plugin"
local PACK = "kickside.work.planning:pack"
local PROJECTION = "kickside.work.planning:capacity_lifecycle"

local function report(caller, method, input)
    return caller.call("contract_request", {
        contract = "kickside.work.planning:planning", method = method, value = input,
    })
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

local function capacity(h, sprint, unit, rows)
    local state = steps.ready(h)
    local result, err = report(h.executor, "set_capacity", {
        board_id = h.id, sprint_id = sprint, expected_version = 0, unit = unit,
        rows = rows or { { person = h.executor.id, amount = 8 }, { person = scoped.member().id, amount = 0 } },
    })
    assert(result, steps.detail(err))
    test.eq(result.version, 1)
    return assert(state.attachment_id)
end

local function stored(attachment, sprint)
    return assert(planning_db.with_db(function(db)
        return capacity_repo.get(db, attachment, sprint)
    end))
end

local function task(h, sprint, person, estimate, visibility)
    return steps.create(h, "task", { title = "Task", planning_sprint = sprint and { board = h.id, item = sprint },
        assignee = person and { kind = "user", id = person }, estimate = estimate, visibility_level = visibility })
end

local function caught_up(h): integer
    local target = steps.ready(h).as_of
    local listed = steps.call(h, "contract_request", {
        contract = "kickside.core:threads", method = "list_projections", value = { thread_id = h.id },
    })
    local key
    for _, projection in ipairs(listed.projections) do
        if projection.kind == PROJECTION then key = projection.projection_key end
    end
    local result = steps.call(h, "contract_request", {
        contract = "kickside.core:threads", method = "catch_up_projection",
        value = { thread_id = h.id, kind = PROJECTION, projection_key = assert(key), target_seq = target, max_ticks = 40 },
    })
    test.is_true(result.done)
    local cursor = steps.ready(h).projections[PROJECTION]
    test.is_false(cursor.bootstrapping)
    test.is_true(cursor.last_seq >= target)
    return result.ticks
end

local function define()
    test.describe("Planning capacity reads", function()
        test.it("observes an already committed capacity projection target without a wake", function()
            local h = board(scoped.admin())
            steps.create(h, "sprint", { planning_name = "Sprint" })
            caught_up(h)
            test.eq(caught_up(h), 0)
        end)

        test.it("reads committed Planning attachment state before waiting for a public notice", function()
            local h = board(scoped.admin())
            local id = steps.ready(h).attachment_id
            local reads = 0
            steps.wait_for("component." .. id, "an already registered Planning attachment", function(): boolean
                reads = reads + 1
                return steps.ready(h).attachment_id == id
            end)
            test.eq(reads, 1)
        end)
        test.it("groups authorized sprint points and keeps zero, unset and unassigned capacity distinct", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = board(admin)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local alice, bob, charlie = admin.id, member.id, scoped.member().id
            capacity(h, sprint, "points", { { person = alice, amount = 8 }, { person = bob, amount = 0 } })
            task(h, sprint, alice, 3)
            task(h, sprint, alice)
            task(h, sprint, alice, 99, "private")
            task(h, nil, alice, 199)
            task(h, sprint, charlie, 2)
            task(h, sprint, nil, 5)
            local done = task(h, sprint, alice, 4)
            test.eq(steps.one(h, { op = "transition", item = done, transition = "finish" }).status, "applied")
            local canceled = task(h, sprint, alice, 999)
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
            local people = {}
            for _, row in ipairs(result.rows) do people[row.person] = row end
            test.eq(people[alice].load, 7)
            test.eq(people[alice].capacity, 8)
            test.eq(people[bob].capacity, 0)
            test.is_nil(people[charlie].capacity)

            local workload = assert(report(member, "workload", request))
            test.eq(workload.total.load, 10)
            test.eq(workload.total.items, 4)
            local person
            for _, row in ipairs(workload.rows) do
                if row.person == alice then person = row end
            end
            test.eq(assert(person).load, 3)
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

        test.it("stores capacity outside Work fields and refuses invalid rows and reader deletion", function()
            local admin, reader = scoped.admin(), scoped.member()
            local h = board(admin)
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            local outcome = steps.one(h, { op = "set", item = sprint, values = { planning_capacity = {
                unit = "points", rows = { { person = admin.id, amount = 15 } },
            } } })
            test.eq(outcome.status, "invalid")

            local request = { board_id = h.id, sprint_id = sprint, expected_version = 1, unit = "points" }
            for _, rows in ipairs({
                { { person = admin.id, amount = 3 }, { person = admin.id, amount = 8 } },
                { { person = admin.id, amount = -1 } },
            }) do
                request.rows = rows
                local result, err = report(admin, "set_capacity", request)
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.INVALID)
            end

            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local deleted, err = reader.call("delete", {}, id)
            test.is_nil(deleted)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
            local held = assert(report(reader, "check_capacity", { board_id = h.id, sprint_id = sprint }))
            test.eq(held.version, 1)
            test.eq(held.total.capacity, 8)
            test.eq(#held.rows, 2)
        end)

        test.it("retires capacity after the installed sweep purges a sprint", function()
            local h = board(scoped.admin())
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 0, tombstone_days = 30 } } }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            steps.wait_for("component." .. h.id, "sprint purge", function(): boolean
                local page = steps.call(h, "query", {
                    include_trashed = true, where = { field = "id", op = "eq", value = sprint },
                })
                return #page.items == 0
            end)
            caught_up(h)
            test.is_nil(stored(id, sprint).version)
        end)

        test.it("retires capacity when its sprint moves to another board", function()
            local admin = scoped.admin()
            local source, target = board(admin), board(admin)
            local sprint = steps.create(source, "sprint", { planning_name = "Sprint" })
            local id = capacity(source, sprint, "points")
            local started = assert(source.call("move", { item = sprint, to_board = target.id, key = "move-capacity",
                map = { type = {}, state = {}, fields = {}, relations = {} } }))
            steps.wait_for_job(started.job_id, true)
            test.eq(steps.call(source, "move_status", { move_id = started.move_id }).status, "done")
            caught_up(source)
            test.is_nil(stored(id, sprint).version)
        end)

        test.it("keeps restorable capacity when the lifecycle feed resets after a board prefix change", function()
            local admin = scoped.admin()
            local h = board(admin)
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            capacity(h, sprint, "points")
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            caught_up(h)

            assert(h.call("apply_schema", { declaration = { key_prefix = fixture.fresh_prefix() } }))
            caught_up(h)
            test.eq(steps.one(h, { op = "restore", item = sprint }).status, "applied")
            local result = assert(report(admin, "check_capacity", { board_id = h.id, sprint_id = sprint }))
            test.eq(result.version, 1)
            test.eq(result.total.capacity, 8)
        end)

        test.it("drains the deleted attachment without changing another board's capacity", function()
            local admin = scoped.admin()
            local h, other = board(admin), scoped.board(admin)
            assert(other.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local other_sprint = steps.create(other, "sprint", { planning_name = "Another sprint" })
            local id = capacity(h, sprint, "points")
            capacity(other, other_sprint, "minutes")
            local refused, err = other.call("apply_schema", { declaration = { plugins = {} } })
            test.is_nil(refused)
            test.eq(assert(err):details().code, "migration_required")
            local deletion = steps.call(h, "delete", {})
            steps.wait_for_job(deletion.job_id)
            steps.wait_for("component." .. id, "Planning attachment cleanup", function(): boolean
                return stored(id, sprint).version == nil
            end)
            local held = assert(report(admin, "check_capacity", { board_id = other.id, sprint_id = other_sprint }))
            test.eq(held.version, 1)
        end)

        test.it("reactivates Planning with a new attachment and unset capacity", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            local enabled = { declaration = { plugins = { { use = PLUGIN } } } }
            assert(h.call("apply_schema", enabled))
            local id = steps.ready(h).attachment_id
            assert(h.call("apply_schema", { declaration = { plugins = {} } }))
            steps.wait_for_plugins(h)
            assert(h.call("apply_schema", enabled))
            test.is_true(steps.ready(h).attachment_id ~= id)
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
