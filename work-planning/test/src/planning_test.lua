-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local uuid = require("uuid")
local contract = require("contract")
local funcs = require("funcs")
local http_client = require("http_client")
local registry = require("registry")
local gateway = require("gateway")
local scoped = require("scoped")
local fixture = require("fixture")
local operations = require("operations")
local steps = require("steps")
local PACK = "kickside.work.planning:pack"
local PLUGIN = "kickside.work.planning:plugin"
local SPRINTS = "kickside.work.planning:sprints"

local function create_board(admin: scoped.Session): fixture.Handle
    local created, err = admin.call("create", { idempotency_key = uuid.v4(), pack = PACK })
    assert(created, steps.detail(err))
    local id = created.board_id :: string
    return { id = id, prefix = assert(admin.call("get_schema", {}, id)).key_prefix :: string, actor = admin.actor, executor = admin,
        call = function(method: string, request: unknown): (unknown, error?) return admin.call(method, request, id) end }
end

local function custom_board(admin, extra_fields)
    return scoped.board(admin, {
        key_prefix = fixture.fresh_prefix(),
        fields = extra_fields or { { code = "title", form = "text" } },
        item_types = { { id = "bug", process = "triage", fields = { "title" } } },
        processes = { { id = "triage", initial = "inbox", states = { { id = "inbox", category = "triage" } } } },
    })
end

local function install_request(board)
    return { board_id = board.id, pack = PACK, expected_generation = 1, key = "planning",
        plugin_configs = { [PLUGIN] = { issue_types = { "bug" } } } }
end

local function find(entries, name, key)
    for _, entry in ipairs(entries) do if entry[key] == name then return entry end end
end

local function planning(caller, method, input)
    return caller.call("contract_request", { contract = SPRINTS, method = method, value = input })
end

local function close_sprint(caller, board, sprint_id)
    local preview = assert(planning(caller, "plan_close", { board_id = board.id, sprint_id = sprint_id }))
    local result = assert(planning(caller, "close", { key = uuid.v4(), snapshot = preview.snapshot, token = preview.token }))
    test.is_true(result.applied)
end

local function sprint(board, type_id, active)
    local id = steps.create(board, type_id or "sprint", {
        planning_name = "Period", planning_start = "2026-11-01", planning_end = "2026-11-14",
    })
    if active then test.eq(steps.one(board, { op = "transition", item = id, transition = "start" }).status, "applied") end
    return id
end

local function issue(board, sprint_id)
    return steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint_id } })
end

local function define()
    test.describe("Work Planning HTTP", function()
        local preview_path = "/api/work/sprints/plan_close"
        local close_path = "/api/work/sprints/close"

        test.it("uses active passwordless Users accounts for Planning members", function()
            local member = scoped.member()
            local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
            local found = assert(users:get_user({ identifier = member.id }))
            test.is_true(found.ok, found.error)
            test.eq(found.user.status, "active")
            test.is_false(found.user.has_password)
            test.is_false(found.user.provisioning_pending)
        end)

        test.it("previews and commits rollover as a board writer", function()
            local owner, member = scoped.admin(), scoped.member()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local target = sprint(board, "sprint", false)
            local unfinished = issue(board, source)
            local request = { board_id = board.id, sprint_id = source, rollover_id = target }

            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local denied = member.http("POST", preview_path, request)
            test.eq(denied.status, 403, denied.raw)
            test.eq(denied.body.details.code, "planning_write_required")
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local planned = member.http("POST", preview_path, request)
            test.eq(planned.status, 200, planned.raw)
            test.is_true(planned.body.success)
            local preview = planned.body.data
            test.eq(preview.snapshot.rollover_id, target)
            test.eq(#preview.snapshot.members, 1)
            test.eq(preview.snapshot.members[1].item_id, unfinished)
            test.eq(assert(steps.get(board, source)).item.state, "active")

            local commit = { key = "http-close", snapshot = preview.snapshot, token = preview.token }
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local denied_commit = member.http("POST", close_path, commit)
            test.eq(denied_commit.status, 403, denied_commit.raw)
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local closed = member.http("POST", close_path, commit)
            test.eq(closed.status, 200, closed.raw)
            test.is_true(closed.body.success)
            test.is_true(closed.body.data.applied)
            test.eq(assert(steps.get(board, source)).item.state, "closed")
            test.eq(assert(steps.get(board, unfinished)).item.values.planning_sprint.item, target)
        end)

        test.it("returns typed failures for an ineligible destination and a stale preview", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local request = { board_id = board.id, sprint_id = source, rollover_id = source }
            local invalid = owner.http("POST", preview_path, request)
            test.eq(invalid.status, 400, invalid.raw)
            test.eq(invalid.body.kind, errors.INVALID)
            test.eq(invalid.body.details.code, "planning_rollover_ineligible")

            request.rollover_id = nil
            local planned = owner.http("POST", preview_path, request)
            test.eq(planned.status, 200, planned.raw)
            local preview = planned.body.data
            issue(board, source)
            local stale = owner.http("POST", close_path, { key = "http-stale", snapshot = preview.snapshot, token = preview.token })
            test.eq(stale.status, 409, stale.raw)
            test.eq(stale.body.kind, errors.CONFLICT)
            test.eq(stale.body.details.code, "planning_snapshot_stale")
            test.eq(assert(steps.get(board, source)).item.state, "active")
        end)
    end)

    test.describe("sprint close contract", function()
        local key = "kickside.work.planning:encryption_key_variable"
        local original: registry.Entry?
        test.after_each(function()
            if original then
                local changes = assert(registry.snapshot()):changes()
                changes:update(original)
                assert(changes:apply())
                original = nil
            end
        end)

        test.it("previews with the declared key and reports an unavailable key", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local request = { board_id = board.id, sprint_id = sprint(board, "sprint", true) }
            test.not_nil(assert(planning(owner, "plan_close", request)).token)

            local missing = assert(registry.get(key))
            test.eq(missing.kind, "env.variable")
            test.eq(missing.data.default, "ENCRYPTION_KEY")
            local policy = assert(registry.get("kickside.work.planning.security:secret_key_access"))
            test.eq(policy.data.policy.resources[2], "ENCRYPTION_KEY")
            original = assert(registry.get(key))
            missing.data.default = "WORK_PLANNING_TEST_MISSING_ENCRYPTION_KEY"
            local changes = assert(registry.snapshot()):changes()
            changes:update(missing)
            assert(changes:apply())

            local preview, err = planning(owner, "plan_close", request)
            test.is_nil(preview)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "planning_token_unavailable")
        end)

        test.it("declares the same signed preview in plan output and close input", function()
            local owner = scoped.admin()
            local contract = assert(owner.call("declaration", { id = SPRINTS })).data
            local output = assert(find(contract.methods, "plan_close", "name")).output_schemas[1].definition :: string
            local input = assert(find(contract.methods, "close", "name")).input_schemas[1].definition :: string
            for _, field in ipairs({ "snapshot", "token" }) do
                local property = '"' .. field .. '"%s*:%s*(%b{})'
                test.eq(assert(input:match(property)), assert(output:match(property)), field)
            end
        end)
    end)

    test.describe("planning pack", function()
        test.it("discovers and installs sprint, milestone, and tracked issue references", function()
            local admin = scoped.admin()
            local packs = assert(admin.call("list_packs", {})).packs
            test.is_nil(assert(find(packs, PACK, "id"), "planning pack is discoverable").problem)
            local board = create_board(admin)
            local schema = assert(board.call("get_schema", {}))
            test.eq(schema.pack.id, PACK)
            local sprint = steps.create(board, "sprint", { planning_name = "Sprint 1", planning_start = "2026-11-01", planning_end = "2026-11-14" })
            local milestone = steps.create(board, "milestone", { planning_name = "Release", planning_start = "2026-11-01", planning_end = "2026-12-01", planning_goal = "Ship" })
            test.eq(assert(steps.get(board, sprint)).item.state, "planned")
            test.eq(assert(steps.get(board, milestone)).item.values.planning_goal, "Ship")
            local issue = steps.create(board, "issue", { title = "Instrument jobs", planning_sprint = { board = board.id, item = sprint },
                planning_milestone = { board = board.id, item = milestone } })
            test.eq(assert(steps.get(board, issue)).item.values.planning_milestone.item, milestone)
            for _, code in ipairs({ "planning_sprint", "planning_milestone" }) do
                local field = assert(find(schema.compiled.fields, code, "code"))
                test.eq(field.type, "item")
                test.eq(field.cardinality, "one")
                test.eq(field.index, "key")
                test.is_true(field.track)
            end
        end)

        test.it("validates start and end dates on the Work transition", function()
            local board = create_board(scoped.admin())
            for _, type_id in ipairs({ "sprint", "milestone" }) do
                local item = steps.create(board, type_id, { planning_name = "Bad dates", planning_start = "2026-11-14", planning_end = "2026-11-01" })
                test.eq(#steps.get(board, item, { "transitions" }).transitions, 0)
                local refused = steps.one(board, { op = "transition", item = item, transition = "start" })
                test.eq(refused.findings[1].code, "planning_dates_out_of_order")
                local changed = steps.one(board, { op = "transition", item = item, transition = "start", values = { planning_end = "2026-11-14" } })
                test.eq(changed.status, "applied")
                test.eq(assert(steps.get(board, item)).item.state, "active")
                local ordered = steps.create(board, type_id, { planning_name = "Good dates", planning_start = "2026-11-01", planning_end = "2026-11-14" })
                test.eq(#steps.get(board, ordered, { "transitions" }).transitions, 1)
                local reversed = steps.one(board, { op = "transition", item = ordered, transition = "start", values = { planning_end = "2026-10-31" } })
                test.eq(reversed.findings[1].code, "planning_dates_out_of_order")
            end
        end)

        test.it("only accepts the matching period type for each planning reference", function()
            local board = create_board(scoped.admin())
            local sprint_id, milestone_id = sprint(board), sprint(board, "milestone")
            local item = issue(board, sprint_id)
            local cases = { planning_sprint = milestone_id, planning_milestone = sprint_id }
            for field, target in pairs(cases) do
                local refused = steps.one(board, { op = "set", item = item, values = { [field] = { board = board.id, item = target } } })
                test.eq(refused.status, "invalid")
                test.eq(refused.findings[1].code, "invalid_reference")
                test.eq(refused.findings[1].field, field)
            end
        end)

        test.it("plans field adoption on populated custom types and requires board administration", function()
            local admin = scoped.admin()
            local board = custom_board(admin)
            local bug = steps.create(board, "bug", { title = "Keep me" })
            local request = install_request(board)
            local writer = scoped.member()
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local denied, denial = writer.call("pack_plan", request)
            test.is_nil(denied)
            test.not_nil(denial)
            local plan, err = admin.call("pack_plan", request)
            assert(plan, steps.detail(err))
            test.eq(#plan.conflicts, 0)
            test.eq(plan.generation, 2)
            test.eq(assert(admin.call("pack_apply", request)).status, "done")
            local schema = assert(board.call("get_schema", {}))
            local fields = assert(find(schema.compiled.item_types, "bug", "id")).fields
            test.eq(table.concat(fields, ","), "title,planning_sprint,planning_milestone")
            test.eq(assert(steps.get(board, bug)).item.values.title, "Keep me")
        end)

        test.it("reports schema collisions for the administrator to resolve", function()
            local admin = scoped.admin()
            local board = custom_board(admin, { { code = "title", form = "text" }, { code = "planning_sprint", form = "text" } })
            local request = install_request(board)
            for _, method in ipairs({ "pack_plan", "pack_apply" }) do
                local reply, err = admin.call(method, request)
                test.is_nil(reply)
                test.eq(assert(err):details().code, "plugin_schema_collision")
            end
        end)
    end)
    test.describe("planning plugin adoption", function()
        test.it("plans and applies Planning-owned periods on a Kanban board", function()
            local admin = scoped.admin()
            local board = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "kickside.work.kanban:pack")
            local schema = assert(board.call("get_schema", {}))
            local request = {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { issue_types = { "task" }, epic_types = { "epic" }, epic_due_field = "due_date" } },
            }
            local plan = admin.http("POST", admin.route(board.id, "plan_schema"), request)
            test.eq(plan.status, 200, plan.raw)
            for _, kind in ipairs({ "sprint", "milestone" }) do
                test.eq(assert(find(plan.body.data.changes, "item_type " .. kind, "code"), kind).what, "add")
            end
            request.expected_generation = schema.generation
            assert(board.call("apply_schema", request))
            local applied = assert(board.call("get_schema", {}))
            for _, kind in ipairs({ "sprint", "milestone" }) do
                test.eq(assert(find(applied.compiled.item_types, kind, "id")).plugin, PLUGIN)
            end
            for _, code in ipairs({ "planning_name", "planning_sprint", "planning_milestone" }) do
                test.eq(assert(find(applied.compiled.fields, code, "code")).plugin, PLUGIN)
            end
            local task = assert(find(applied.compiled.item_types, "task", "id"))
            local epic = assert(find(applied.compiled.item_types, "epic", "id"))
            test.eq(task.fields[#task.fields - 1], "planning_sprint")
            test.eq(task.fields[#task.fields], "planning_milestone")
            test.eq(epic.fields[#epic.fields], "planning_start")
        end)

        test.it("offers the Sprints board panel to board readers and serves its bundle", function()
            local owner, member = scoped.admin(), scoped.member()
            local board = create_board(owner)
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local reply = member.http("POST", member.route(board.id, "get_schema"), { include_extensions = true })
            test.eq(reply.status, 200, reply.raw)
            local panel = assert(find(reply.body.data.extensions or {}, "kickside.work.planning:sprints_panel", "id"), reply.raw)
            test.eq(panel.slot, "board_panel")
            test.eq(panel.target, "board:sprints")
            test.eq(panel.tag, "kickside-work-planning-sprints")
            test.eq(panel.access, "read")
            test.eq(panel.plugin, PLUGIN)
            local bundle, err = http_client.get(gateway.url("/kickside-work-planning/sprints.js"))
            assert(bundle and not err, tostring(err))
            test.eq(bundle.status_code, 200)
            test.is_true(bundle.body:find('from "@wippy-fe/proxy"', 1, true) ~= nil, "the bundle defines its element")
        end)

        test.it("refuses to save an absent issue type with the same finding as schema review", function()
            local admin = scoped.admin()
            local board = custom_board(admin)
            local plugins = { { use = PLUGIN } }
            assert(board.call("apply_schema", { declaration = { plugins = plugins } }))
            local config = { issue_types = { "absent_epic" } }
            local plan = admin.http("POST", admin.route(board.id, "plan_schema"), {
                declaration = { plugins = plugins }, plugin_configs = { [PLUGIN] = config },
            })
            test.eq(plan.status, 400, plan.raw)
            test.eq(plan.body.kind, errors.INVALID)
            test.eq(plan.body.details.code, "invalid_schema")
            test.eq(plan.body.details.item_type, "absent_epic")

            local reply = admin.http("POST", admin.route(board.id, "configure_plugin"), { plugin = PLUGIN, config = config })
            local plugin = assert(find(assert(board.call("get_schema", {})).plugins, PLUGIN, "plugin"))
            local persisted = plugin.config and plugin.config.issue_types and plugin.config.issue_types[1]
            test.eq(reply.status, 400, reply.raw .. " persisted issue type: " .. tostring(persisted))
            test.eq(reply.body.kind, plan.body.kind)
            test.eq(reply.body.details.code, plan.body.details.code)
            test.eq(reply.body.details.item_type, plan.body.details.item_type)
            test.is_nil(persisted)
        end)

        test.it("refuses the pack's own item types through the declared configuration schema", function()
            local admin = scoped.admin()
            local board = custom_board(admin)
            local plugins = { { use = PLUGIN } }
            assert(board.call("apply_schema", { declaration = { plugins = plugins } }))
            for _, own in ipairs({ "issue", "sprint", "milestone" }) do
                local reply = admin.http("POST", admin.route(board.id, "configure_plugin"), { plugin = PLUGIN, config = { issue_types = { own } } })
                test.eq(reply.status, 400, reply.raw)
                test.eq(reply.body.kind, errors.INVALID)
                test.eq(reply.body.details.code, "plugin_config_invalid", reply.raw)
            end
        end)

        test.it("provisions a board-owned root attachment", function()
            local admin = scoped.admin()
            local board = custom_board(admin)
            assert(board.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))

            local id = assert(steps.ready(board).attachment_id)
            local attachment = assert(admin.call("get_meta", {}, id))
            test.is_nil(attachment.parent_id)
            test.eq(attachment.meta.owner, board.id)
        end)
    end)
    test.describe("close sprint preview", function()
        test.it("previews only unfinished live members at one head and binds the rollover", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local next_sprint = sprint(board, "sprint", false)
            local open = issue(board, source)
            local done = issue(board, source)
            local canceled = issue(board, source)
            local trashed = issue(board, source)
            issue(board, next_sprint)
            test.eq(steps.one(board, { op = "transition", item = done, transition = "complete" }).status, "applied")
            test.eq(steps.one(board, { op = "transition", item = canceled, transition = "cancel" }).status, "applied")
            test.eq(steps.one(board, { op = "delete", item = trashed }).status, "applied")
            local ready, err = planning(owner, "plan_close", { board_id = board.id, sprint_id = source, rollover_id = next_sprint })
            assert(ready, steps.detail(err))
            local live = assert(steps.get(board, source))
            test.eq(ready.snapshot.head, live.as_of)
            test.eq(ready.snapshot.generation, live.generation)
            test.eq(ready.snapshot.sprint_version, live.item.version)
            test.eq(ready.snapshot.rollover_id, next_sprint)
            test.eq(#ready.snapshot.members, 1)
            test.eq(ready.snapshot.members[1].item_id, open)
            test.eq(ready.snapshot.members[1].version, steps.version(board, open))
            test.not_nil(ready.token)
            test.eq(live.item.state, "active")
        end)

        test.it("rejects inactive plugins, read-only callers and ineligible destinations", function()
            local owner, reader = scoped.admin(), scoped.member()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local target = sprint(board, "sprint", true)
            close_sprint(owner, board, target)
            local milestone = sprint(board, "milestone", false)
            local unplanned = custom_board(owner)
            local other = sprint(create_board(owner), "sprint", false)
            assert(board.call("grant", { subject_id = reader.id, mask = 1 }))
            local result, err = planning(reader, "plan_close", { board_id = board.id, sprint_id = source })
            test.is_nil(result)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            for _, rollover in ipairs({ source, target, other, milestone }) do
                local result, err = planning(owner, "plan_close", { board_id = board.id, sprint_id = source, rollover_id = rollover })
                test.is_nil(result)
                test.eq(err:details().code, "planning_rollover_ineligible")
            end
            local result, err = planning(owner, "plan_close", { board_id = unplanned.id, sprint_id = source })
            test.is_nil(result)
            test.eq(err:details().code, "plugin_inactive")
        end)

        test.it("refuses a hidden completed member without returning a selection", function()
            local owner, writer = scoped.admin(), scoped.member()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            issue(board, source)
            local hidden = issue(board, source)
            assert(board.call("apply_schema", { declaration = {
                fields = { { code = "level", form = "text", index = "key" } },
                item_types = { { id = "issue", process = "planning_issue", fields = { "title", "planning_sprint", "planning_milestone", "level" } } },
                visibility = { field = "level", bypass = "admin", levels = { { id = "private", holders = { { user = owner.id } } } } },
            } }))
            steps.rebuilt(board, "level", "private")
            test.eq(steps.one(board, { op = "set", item = hidden, values = { level = "private" } }).status, "applied")
            steps.rebuilt(board, "level", "private")
            test.eq(steps.one(board, { op = "transition", item = hidden, transition = "complete" }).status, "applied")
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local result, err = planning(writer, "plan_close", { board_id = board.id, sprint_id = source })
            test.is_nil(result)
            test.eq(err:details().code, "selection_restricted")
            local ready, owner_err = planning(owner, "plan_close", { board_id = board.id, sprint_id = source })
            assert(ready, steps.detail(owner_err))
            test.eq(#ready.snapshot.members, 1)
        end)

        test.it("requires write access to the sprint reference on every affected item", function()
            local owner, writer = scoped.admin(), scoped.member()
            local board = custom_board(owner)
            assert(board.call("apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { issue_types = { "bug" } } },
            }))
            local membership = assert(find(assert(board.call("get_schema", {})).compiled.fields, "planning_sprint", "code"))
            test.eq(membership.plugin, PLUGIN)
            assert(board.call("apply_schema", { declaration = { fields = {
                { id = membership.id, code = "planning_sprint", access = { write = { { group = "app.security:work_admin" } } } },
            } } }))
            local source = sprint(board, "sprint", true)
            local member = steps.create(board, "bug", { planning_sprint = { board = board.id, item = source } })
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local result, err = planning(writer, "plan_close", { board_id = board.id, sprint_id = source })
            test.is_nil(result)
            test.eq(assert(err):details().code, "selection_restricted")
            local denied = assert(writer.call("apply", { ops = { { op = "set", item = member, clear = { "planning_sprint" } } } }, board.id))
            test.eq(denied.outcomes[1].status, "denied")

            local permitted = scoped.admin()
            assert(board.call("grant", { subject_id = permitted.id, mask = 3 }))
            local ready = assert(planning(permitted, "plan_close", { board_id = board.id, sprint_id = source }))
            local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
            local revoked = assert(users:apply_sourced_groups({
                identifier = permitted.id, source = "work-planning-harness", group_ids = { "kickside.security.groups:members" },
            }))
            test.is_true(revoked.ok)
            test.eq(revoked.groups_removed, 1)
            local closed, close_err = planning(permitted, "close", { key = "revoked-field", snapshot = ready.snapshot, token = ready.token })
            test.is_nil(closed)
            test.eq(assert(close_err):details().code, "selection_restricted")
            test.eq(assert(steps.get(board, source)).item.state, "active")
            test.eq(assert(steps.get(board, member)).item.values.planning_sprint.item, source)
        end)

    end)

    test.describe("close sprint commit", function()
        test.it("rejects board definitions for the Planning-owned sprint workflow", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local reply = owner.http("POST", owner.route(board.id, "apply_schema"), {
                declaration = { processes = {
                    { id = "planning_sprint", initial = "active", states = { { id = "active", category = "started" } } },
                } },
            })
            test.eq(reply.status, 400, reply.raw)
            test.eq(reply.body.details.code, "plugin_schema_collision")
            close_sprint(owner, board, source)
            test.eq(assert(steps.get(board, source)).item.state, "closed")
        end)

        test.it("rejects board definitions for the Planning-owned sprint item type", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local reply = owner.http("POST", owner.route(board.id, "apply_schema"), {
                declaration = { item_types = {
                    { id = "sprint", process = "planning_period", fields = { "planning_name" } },
                } },
            })
            test.eq(reply.status, 400, reply.raw)
            test.eq(reply.body.details.code, "plugin_schema_collision")
        end)

        test.it("requires a preview to close a sprint and refuses new membership after closure", function()
            local owner, writer = scoped.admin(), scoped.member()
            local board = create_board(owner)
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local source = sprint(board, "sprint", true)
            local member = issue(board, source)
            local other = steps.create(board, "issue")
            local direct = { op = "transition", item = source, transition = "close" }
            local bypass = assert(writer.call("apply", { ops = { direct }, source = "planning",
                origin = { close_key = "spoofed", sprint_id = source } }, board.id)).outcomes[1]
            test.eq(bypass.findings and bypass.findings[1].code, "transition_preparer_required")
            local ordinary = steps.one(board, direct)
            test.eq(ordinary.findings and ordinary.findings[1].code, "transition_preparer_required")
            direct.force = true
            local forced = steps.one(board, direct)
            test.eq(forced.findings[1].code, "transition_preparer_required")
            local key = assert(steps.get(board, source)).item.key
            for _, force in ipairs({ false, true }) do
                local bulk = assert(board.call("bulk", { key = "protected-bulk-" .. tostring(force),
                    query = { where = { field = "key", op = "eq", value = key } },
                    ops_template = { { op = "transition", transition = "close", force = force } } }))
                local status = operations.finished(board, bulk)
                test.eq(status.denied, 1)
                test.eq(status.applied, 0)
            end
            local offered = assert(steps.get(board, source, { "transitions" })).transitions
            test.not_nil(find(offered, "close", "id"))
            local preview = assert(planning(writer, "plan_close", { board_id = board.id, sprint_id = source }))
            local request = { key = "protected-close", snapshot = preview.snapshot, token = preview.token }
            local closed = assert(planning(writer, "close", request))
            test.is_true(closed.applied)
            local replay = assert(planning(writer, "close", request))
            test.is_true(replay.replayed)
            test.eq(replay.seq, closed.seq)
            test.is_nil(assert(steps.get(board, member)).item.values.planning_sprint)
            local values = { planning_sprint = { board = board.id, item = source } }
            for _, op in ipairs({ { op = "create", type = "issue", values = values }, { op = "set", item = other, values = values } }) do
                test.eq(steps.one(board, op).findings[1].code, "invalid_reference")
            end
            local milestone = sprint(board, "milestone", true)
            test.eq(steps.one(board, { op = "transition", item = milestone, transition = "close" }).status, "applied")
        end)
        test.it("exposes sprint operations alongside the Work agent's pack administration tools", function()
            local owner = scoped.admin("app:work_agent_tools")
            local board = scoped.board(owner, { key_prefix = fixture.fresh_prefix() })
            local schema = steps.call(board, "get_schema", {})
            test.eq(assert(board.call("pack_apply", { pack = PACK, expected_generation = schema.generation,
                key = "planning-trait" })).status, "done")
            local executor = funcs.new():with_actor(owner.actor):with_scope(owner.scope)
            local agent, err = executor:call("app:compile_work_agent", { board_id = board.id })
            assert(agent, steps.detail(err))
            local tools = {}
            for _, tool in pairs(agent.tools) do tools[tool.registry_id] = true end
            test.is_true(tools["kickside.work.planning.traits:plan_close"])
            test.is_true(tools["kickside.work.planning.traits:close"])
            test.is_true(tools["kickside.work.traits:pack_plan"])
            test.is_true(tools["kickside.work.traits:pack_apply"])
            local source = sprint(board, "sprint", true)
            local preview, preview_err = executor:call("app:call_work_agent_tools", { board_id = board.id, calls = {
                { name = "WorkPlanCloseSprint", arguments = { board_id = board.id, sprint_id = source } },
            } })
            assert(preview, steps.detail(preview_err))
            local ready = assert(preview.WorkPlanCloseSprint.result)
            local close, close_err = executor:call("app:call_work_agent_tools", { board_id = board.id, calls = {
                { name = "WorkCloseSprint", arguments = { key = "agent-close", snapshot = ready.snapshot, token = ready.token } },
            } })
            assert(close, steps.detail(close_err))
            test.is_true(close.WorkCloseSprint.result.applied)
        end)

        test.it("rolls unfinished issues forward atomically and replays the same close", function()
            local owner, writer = scoped.admin(), scoped.member()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local target = sprint(board, "sprint", false)
            local open = issue(board, source)
            local done = issue(board, source)
            local canceled = issue(board, source)
            assert(steps.one(board, { op = "transition", item = done, transition = "complete" }).status == "applied")
            assert(steps.one(board, { op = "transition", item = canceled, transition = "cancel" }).status == "applied")
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local preview = assert(planning(writer, "plan_close", { board_id = board.id, sprint_id = source, rollover_id = target }))
            local request = { key = "rollover", snapshot = preview.snapshot, token = preview.token }
            local committed, err = planning(writer, "close", request)
            assert(committed, steps.detail(err))
            test.is_true(committed.applied)
            test.eq(#committed.outcomes, 2)
            test.eq(assert(steps.get(board, source)).item.state, "closed")
            test.eq(assert(steps.get(board, open)).item.values.planning_sprint.item, target)
            for _, retained in ipairs({ done, canceled }) do
                test.eq(assert(steps.get(board, retained)).item.values.planning_sprint.item, source)
            end
            local history = assert(board.call("list_history", { item = { id = open } })).entries
            local changed = assert(find(history, "planning_sprint", "field"))
            test.eq(changed.before.item, source)
            test.eq(changed.after.item, target)
            test.eq(changed.source, "planning")
            local replay, replay_err = planning(writer, "close", request)
            assert(replay, steps.detail(replay_err))
            test.is_true(replay.replayed)
            test.eq(replay.seq, committed.seq)
        end)

        test.it("clears membership for backlog and can close an empty sprint", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local open = issue(board, source)
            local preview = assert(planning(owner, "plan_close", { board_id = board.id, sprint_id = source }))
            local result, err = planning(owner, "close", { key = "backlog", snapshot = preview.snapshot, token = preview.token })
            assert(result and result.applied, steps.detail(err))
            local cleared = assert(steps.get(board, open)).item
            test.is_nil(cleared.values.planning_sprint)
            test.eq(cleared.value_states.planning_sprint, "cleared")
            local empty = sprint(board, "sprint", true)
            local ready = assert(planning(owner, "plan_close", { board_id = board.id, sprint_id = empty }))
            test.eq(#ready.snapshot.members, 0)
            local closed = assert(planning(owner, "close", { key = "empty", snapshot = ready.snapshot, token = ready.token }))
            test.eq(#closed.outcomes, 1)
            test.eq(assert(steps.get(board, empty)).item.state, "closed")
        end)

        test.it("rejects stale previews after membership, lifecycle, destination or schema changes", function()
            local owner = scoped.admin()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local target = sprint(board, "sprint", true)
            local open = issue(board, source)
            local function stale(key, change)
                local ready = assert(planning(owner, "plan_close", { board_id = board.id, sprint_id = source, rollover_id = target }))
                change()
                local result, err = planning(owner, "close", { key = key, snapshot = ready.snapshot, token = ready.token })
                test.is_nil(result)
                test.eq(err:details().code, "planning_snapshot_stale")
                test.eq(assert(steps.get(board, source)).item.state, "active")
            end
            stale("new-member", function() issue(board, source) end)
            stale("late-completion", function()
                assert(steps.one(board, { op = "transition", item = open, transition = "complete" }).status == "applied")
            end)
            stale("changed-schema", function()
                assert(board.call("apply_schema", { declaration = { fields = { { code = "estimate", form = "int" } } } }))
            end)
            local compiled = assert(board.call("get_schema", {})).compiled
            steps.wait_for("component." .. board.id, "schema migration before the destination preview", function(): boolean
                for _, item in ipairs(assert(board.call("query", {})).items) do
                    local item_type = assert(find(compiled.item_types, item.type, "id"))
                    local process = assert(find(compiled.processes, item_type.process, "id"))
                    if process.migration == "follow" and item.process_generation ~= process.generation then return false end
                end
                return true
            end)
            stale("closed-destination", function()
                close_sprint(owner, board, target)
            end)
            test.eq(assert(steps.get(board, open)).item.values.planning_sprint.item, source)
        end)

        test.it("authenticates the proposed rollover and binds the snapshot to its caller", function()
            local owner, writer = scoped.admin(), scoped.member()
            local board = create_board(owner)
            local source = sprint(board, "sprint", true)
            local target = sprint(board, "sprint", false)
            issue(board, source)
            assert(board.call("grant", { subject_id = writer.id, mask = 3 }))
            local ready = assert(planning(owner, "plan_close", { board_id = board.id, sprint_id = source, rollover_id = target }))
            local request = { key = "invalid", snapshot = ready.snapshot, token = ready.token }
            local result, err = planning(writer, "close", request)
            test.is_nil(result)
            test.eq(err:details().code, "planning_snapshot_invalid")
            request.snapshot.rollover_id = nil
            local result, err = planning(owner, "close", request)
            test.is_nil(result)
            test.eq(err:details().code, "planning_snapshot_invalid")
            local snapshot = ready.snapshot
            local direct, direct_err = board.call("apply", {
                key = "invalid-direct", expected_head = snapshot.head,
                ops = { { op = "transition", item = source, transition = "close", expect_version = snapshot.sprint_version,
                    input = { snapshot = snapshot, token = ready.token } } },
            })
            test.is_nil(direct)
            test.eq(assert(direct_err):details().code, "planning_snapshot_invalid")
            test.eq(assert(steps.get(board, source)).item.state, "active")
        end)
    end)

end

return { run = test.run_cases(define) }
