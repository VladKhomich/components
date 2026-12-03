-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local revision = require("revision")

local scoped = require("scoped")
local fixture = require("fixture")
local uuid = require("uuid")
local json = require("json")
local component = require("component")
local probe = require("probe")
local provider = require("provider")
local steps = require("steps")

type Map = { [string]: unknown }

local PACK = "app.pack_catalog:kanban_pack"
local originals = {}
local function put(entry: registry.Entry)
    local changes = assert(registry.snapshot()):changes()
    changes:update(entry)
    assert(changes:apply())
end
local owned = {}
local function track(admin, id)
    owned[#owned + 1] = { admin = admin, id = id }
    return id
end
local function empty(admin)
    return track(admin, assert(admin.call("create", { idempotency_key = uuid.v4(), title = "Empty board" })).board_id)
end
local function finish(admin, request): Map
    local started = assert(admin.call("pack_apply", request))
    steps.pack_done(started.job_id)
    return assert(admin.call("move_status", { operation_id = started.operation_id }, request.board_id))
end
local function start(admin, id, pack, starter, key)
    return admin.call("pack_apply", { board_id = id, pack = pack or "app.pack_catalog:kanban_pack", expected_generation = 1,
        key = key or "install", starter = starter })
end
local function install(admin, id, pack, starter, key)
    local result, err = start(admin, id, pack, starter, key)
    if result then
        steps.pack_done(result.job_id)
        local current = assert(admin.call("move_status", { operation_id = result.operation_id }, id))
        result.status = current.status
    end
    return result, err
end
local function schema(admin, id)
    return assert(admin.call("get_schema", {}, id))
end
local function field(declaration, code)
    for _, value in ipairs(declaration.fields) do if value.code == code then return value end end
end
local function invalid_in_catalog(admin, id)
    local pack
    for _, entry in ipairs(assert(admin.call("list_packs", {})).packs) do
        if entry.id == PACK then pack = entry end
    end
    test.eq(assert(pack).problem.code, "invalid_pack")
    local plan, err = admin.call("pack_plan", { board_id = id, pack = PACK, expected_generation = 1 })
    test.is_nil(plan)
    test.eq(err:kind(), errors.INVALID)
    test.eq(err:details().code, "invalid_pack")
end
local function define()
    local extension_case = fixture.bare_profile() and test.it_skip or test.it
    test.describe("packs", function()
        test.after_each(function()
            for _, entry in ipairs(originals) do
                put(entry)
            end
            originals = {}
            for _, board in ipairs(owned) do
                local children = assert(component.list_system({ parent_id = board.id, limit = 100 }))
                for _, child in ipairs(children) do
                    assert(board.admin.call("delete", {}, child.component_id))
                    steps.deleted(child.component_id)
                end
                assert(board.admin.call("delete", {}, board.id))
                steps.deleted(board.id)
            end
            owned = {}
        end)
        test.it("rejects a malformed saved-view definition before committing a pack", function()
            originals[#originals + 1] = assert(registry.get(PACK))
            local invalid = assert(registry.get(PACK))
            local data = invalid.data :: Map
            local first = (data.views :: { Map })[1]
            local view = first.view :: Map
            view.extra_option = true
            put(invalid)

            local admin = scoped.admin()
            local id = empty(admin)
            local request = { board_id = id, pack = PACK, expected_generation = 1, key = "invalid-view", starter = false }
            local result, err = admin.call("pack_apply", request)
            local current = admin.call("get_schema", {}, id)
            test.eq(current and current.generation, 1, "malformed pack committed a schema: " .. json.encode({
                status = result and result.status, error = steps.detail(err),
            }))
            test.is_nil(result)
            test.eq((err :: error):kind(), errors.INVALID)
            invalid_in_catalog(admin, id)
        end)
        test.it("rejects an unavailable saved-view type before planning or committing a pack", function()
            originals[#originals + 1] = assert(registry.get(PACK))
            local entry = assert(registry.get(PACK))
            local data = entry.data :: Map
            local view = (data.views :: { Map })[1].view :: Map
            view.type = "unregistered"
            put(entry)

            local admin = scoped.admin()
            local id = empty(admin)
            local result, err = install(admin, id, PACK, false, "unavailable-view")
            local current = admin.call("get_schema", {}, id)
            test.eq(current and current.generation, 1, "an unavailable saved-view type committed the pack schema")
            test.is_nil(result)
            test.eq((err :: error):details().code, "invalid_view")
            local plan, plan_err = admin.call("pack_plan", { board_id = id, pack = PACK, expected_generation = 1 })
            test.is_nil(plan)
            test.eq((plan_err :: error):details().code, "invalid_view")
        end)
        test.it("validates a saved view against the indexed fields introduced by the pack", function()
            originals[#originals + 1] = assert(registry.get(PACK))
            local entry = assert(registry.get(PACK))
            local data = entry.data :: Map
            local proposed = data.schema :: Map
            local fields = proposed.fields :: { Map }
            fields[#fields + 1] = { code = "points", form = "int", index = "number" }
            local view = (data.views :: { Map })[1].view :: Map
            view.order = { field = "points", dir = "desc" }
            view.where = { field = "points", op = "gte", value = 1 }
            put(entry)

            local admin = scoped.admin()
            local id = empty(admin)
            local plan = assert(admin.call("pack_plan", { board_id = id, pack = PACK, expected_generation = 1 }))
            test.eq(plan.class, "additive")
            test.eq(assert(install(admin, id, PACK, false)).status, "done")
        end)
        test.it("rejects a malformed top-level process list before planning a pack upgrade", function()
            local admin = scoped.admin()
            local id = empty(admin)
            test.eq(assert(install(admin, id, PACK, false)).status, "done")
            originals[#originals + 1] = assert(registry.get(PACK))
            local entry = assert(registry.get(PACK))
            entry.meta.version = "2.0.0"
            local data = entry.data :: Map
            local nested = data.schema :: Map
            nested.processes = data.processes
            data.processes = { { states = {} } }
            put(entry)

            local request = { board_id = id, pack = PACK, expected_generation = 2, key = "invalid-process" }
            local plan, plan_err = admin.call("pack_plan", request)
            local result, err = admin.call("pack_apply", request)
            test.eq(schema(admin, id).generation, 2)
            test.is_nil(plan)
            test.is_nil(result)
            test.eq((plan_err :: error):details().code, "invalid_pack")
            test.eq((err :: error):details().code, "invalid_pack")
            local pack
            for _, candidate in ipairs(assert(admin.call("list_packs", {})).packs) do
                if candidate.id == PACK then pack = candidate end
            end
            test.eq(assert(pack).problem.code, "invalid_pack")
        end)
        test.it("rejects a named object in a registry pack's field list", function()
            originals[#originals + 1] = assert(registry.get(PACK))
            local invalid = assert(registry.get(PACK))
            invalid.data = {
                schema = { fields = { note = { code = "note", form = "text" } } },
                views = {}, automations = {}, traits = {}, requires = {},
                starter = { items = {}, default = false },
            }
            put(invalid)

            local admin = scoped.admin()
            local id = empty(admin)
            local result, err = admin.call("pack_apply", { board_id = id, pack = PACK, expected_generation = 1, key = "mapped-fields" })
            local current = admin.call("get_schema", {}, id)
            test.eq(current and current.generation, 1, "malformed field list committed a schema: " .. json.encode({
                status = result and result.status,
                fields = current and current.declaration.fields, error = steps.detail(err),
            }))
            test.is_nil(result)
            test.eq((err :: error):kind(), errors.INVALID)
            invalid_in_catalog(admin, id)
        end)
        test.it("discovers only scoped pack entries and reports exact plugin availability", function()
            local installed = not fixture.bare_profile()
            local admin, outsider = scoped.admin(), scoped.outsider()
            local listed = assert(admin.call("list_packs", {}))
            local found = {}
            for _, pack in ipairs(listed.packs) do found[pack.id] = pack end
            test.eq(found["app.pack_catalog:kanban_pack"].title, "Kanban")
            test.eq(found["app.pack_catalog:kanban_pack"].version, "1.0.0")
            test.not_nil(found["app.pack_catalog:kanban_pack"].digest)
            test.is_nil(found["app.pack_catalog:hidden_pack"])
            test.eq(found["app.pack_catalog:pipeline_pack"].plugins[1].plugin, "app:schema_template")
            test.eq(found["app.pack_catalog:pipeline_pack"].plugins[1].installed, installed)
            test.is_false(found["app.pack_catalog:missing_pack"].plugins[1].installed)
            local result, err = outsider.call("list_packs", {})
            test.is_nil(result); test.eq(err:kind(), errors.PERMISSION_DENIED)
            local response = admin.http("GET", "/api/work/packs")
            test.eq(response.status, 200, json.encode(response.body))
            local http_packs = {}
            for _, pack in ipairs(response.body.data.packs) do http_packs[pack.id] = pack end
            test.eq(http_packs["app.pack_catalog:kanban_pack"].id, "app.pack_catalog:kanban_pack")
            test.eq(http_packs["app.pack_catalog:kanban_pack"].version, "1.0.0")
            test.eq(http_packs["app.pack_catalog:pipeline_pack"].plugins[1].plugin, "app:schema_template")
            test.eq(http_packs["app.pack_catalog:pipeline_pack"].plugins[1].installed, installed)
            test.is_false(http_packs["app.pack_catalog:missing_pack"].plugins[1].installed)
            test.is_nil(http_packs["app.pack_catalog:hidden_pack"])
        end)
        test.it("installs and upgrades registry counts for WIP approvals retries and option orders", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, "app.pack_catalog:numeric_pack", false))
            local current = schema(admin, id)
            test.eq(current.declaration.policy.wip.review.limit, 5)
            test.eq(current.declaration.fields[1].options[2].order, 2)
            test.eq(current.declaration.processes[1].states[2].release_when.approvals.min, 1)
            test.eq(current.declaration.processes[1].states[3].run.retry.max, 3)
            test.is_false(current.outdated)
            local entry = assert(registry.get("app.pack_catalog:numeric_pack"))
            local original = { id = tostring(entry.id), kind = entry.kind, meta = entry.meta, data = entry.data }
            originals[#originals + 1] = original
            local changed = assert(json.decode(json.encode(original)))
            changed.meta.version = "1.1.0"
            changed.data.schema.policy.wip.review.limit = 6
            local changes = assert(registry.snapshot()):changes()
            changes:update(changed :: registry.Entry); assert(changes:apply())
            test.is_true(schema(admin, id).outdated)
            local request = { board_id = id, pack = "app.pack_catalog:numeric_pack", expected_generation = 2, key = "numeric-upgrade" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(#plan.conflicts, 0)
            test.eq(finish(admin, request).status, "done")
            current = schema(admin, id)
            test.eq(current.declaration.policy.wip.review.limit, 6)
            test.eq(current.pack.version, "1.1.0")
            test.is_false(current.outdated)
        end)
        test.it("refuses a nonintegral registry WIP limit with its declared condition code", function()
            local admin = scoped.admin()
            local id = empty(admin)
            local entry = assert(registry.get("app.pack_catalog:numeric_pack"))
            local original = { id = tostring(entry.id), kind = entry.kind, meta = entry.meta, data = entry.data }
            originals[#originals + 1] = original
            local changed = assert(json.decode(json.encode(original)))
            changed.data.schema.policy.wip.review.limit = 1.5
            local changes = assert(registry.snapshot()):changes()
            changes:update(changed :: registry.Entry); assert(changes:apply())
            local result, err = install(admin, id, "app.pack_catalog:numeric_pack", false)
            test.is_nil(result); test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "wip_policy_invalid")
            local current = schema(admin, id)
            test.eq(current.generation, 1); test.is_nil(current.pack)
        end)
        extension_case("accepts integral plugin template counts and ordering and refuses fractional counts", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            track(admin, h.id)
            local result, err = admin.call("apply_schema", { declaration = { plugins = { { use = "app:numeric_plugin" } } } }, h.id)
            test.is_nil(err, steps.detail(err)); test.not_nil(result)
            test.eq(field(schema(admin, h.id).compiled, "plugin_priority").options[1].order, 1)
            test.eq(schema(admin, h.id).compiled.processes[2].states[1].release_when.approvals.min, 1)
            originals[#originals + 1] = revision.revise("app:numeric_plugin", function(described)
                described.capabilities.schema.template.processes[1].states[1].release_when.approvals.min = 1.5
            end)
            result, err = admin.call("apply_schema", { declaration = { plugins = { { use = "app:numeric_plugin" } } } }, h.id)
            test.is_nil(result); test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "approval_min_invalid")
        end)
        test.it("plans then installs schema provenance shared views and starter items on an empty board", function()
            local admin = scoped.admin()
            local id = empty(admin)
            local plan = assert(admin.call("pack_plan", { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1 }))
            test.eq(plan.class, "additive"); test.eq(#plan.views, 1); test.eq(#plan.conflicts, 0)
            local applied = assert(install(admin, id, nil, true))
            test.eq(applied.status, "done")
            local view = schema(admin, id)
            test.eq(view.pack.id, "app.pack_catalog:kanban_pack"); test.eq(view.pack.version, "1.0.0")
            test.eq(view.pack.digest, plan.digest); test.is_false(view.outdated)
            test.eq(assert(admin.call("count", {}, id)).total, 2)
            local fleet = admin.http("GET", "/api/work/packs/boards")
            test.eq(fleet.status, 200, json.encode(fleet.body))
            local installed
            for _, board in ipairs(fleet.body.data.boards) do if board.board_id == id then installed = board end end
            test.eq(assert(installed).pack, "app.pack_catalog:kanban_pack")
            local shared = admin.http("POST", "/" .. id .. "/list_views", {})
            test.eq(shared.status, 200); test.eq(#shared.body.data.views, 1)
            test.eq(shared.body.data.views[1].title, "All tasks")
            local record = assert(admin.call("get_meta", {}, shared.body.data.views[1].view_id))
            test.eq(record.parent_id, id)
            test.eq(record.meta.owner, id)
            local events = steps.events({ id = id, prefix = "", actor = admin.actor, executor = admin, call = function(op, request) return admin.call(op, request, id) end })
            local schema_events = {}
            for _, event in ipairs(events) do
                if event.type == "kickside.work.events:schema.applied" then schema_events[#schema_events + 1] = event end
            end
            test.eq(#schema_events, 2)
            local function decoded(e) return type(e.body) == "string" and json.decode(e.body) or e.body end
            test.is_nil(decoded(schema_events[1]).pack)
            local event = schema_events[2]
            local body = decoded(event)
            test.eq(body.pack.id, "app.pack_catalog:kanban_pack"); test.not_nil(body.pack.base.schema)
            local entry = assert(registry.get(event.type))
            test.eq(entry.meta.output_kind, assert(registry.find({ [".kind"] = "contract.binding", ["meta.thread_class"] = "work.board" }))[1].id)
            test.eq(entry.data.schema.additionalProperties, false)
            local valid, verr = json.validate(entry.data.schema, body)
            test.is_nil(verr, steps.detail(verr)); test.is_true(valid)
        end)
        test.it("emits schema events that validate for an empty first schema and a pack installed without maps", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            local events = steps.events({ id = id, prefix = "", actor = admin.actor, executor = admin, call = function(op, request) return admin.call(op, request, id) end })
            local schema = assert(registry.get("kickside.work.events:schema.applied")).data.schema
            local applied = 0
            for _, event in ipairs(events) do
                if event.type == "kickside.work.events:schema.applied" then
                    applied = applied + 1
                    local body = type(event.body) == "string" and json.decode(event.body) or event.body
                    local valid, verr = json.validate(schema, body)
                    test.is_nil(verr, steps.detail(verr)); test.is_true(valid, "generation " .. tostring(body.generation))
                end
            end
            test.eq(applied, 2)
        end)
        test.it("requires ADMIN generation agreement empty unprovenanced boards and installed plugins", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            track(admin, h.id)
            assert(h.call("grant", { subject_id = member.id, mask = 3 }))
            local _, denied = member.call("pack_plan", { board_id = h.id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1 })
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
            assert(h.call("apply", { ops = { { op = "create", type = "task", values = { title = "Existing" } } } }))
            local _, occupied = admin.call("pack_plan", { board_id = h.id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1 })
            test.eq(occupied:details().code, "pack_requires_empty_board")
            local id = empty(admin)
            local _, missing = install(admin, id, "app.pack_catalog:missing_pack", false)
            test.eq(missing:kind(), errors.INVALID); test.eq(missing:details().code, "unknown_plugin")
            test.eq(missing:details().plugin, "app:absent_plugin")
            local _, version = admin.call("pack_plan", { board_id = id, pack = "app.pack_catalog:kanban_pack", version = "9.0.0", expected_generation = 1 })
            test.eq(version:details().code, "pack_version_unavailable")
            local _, stale = admin.call("pack_plan", { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 0 })
            test.eq(stale:details().code, "generation_changed")
        end)
        test.it("plans with board ADMIN independently of READ and WRITE", function()
            local owner, admin = scoped.admin(), scoped.admin()
            local h = scoped.board(owner)
            track(owner, h.id)
            assert(h.call("grant", { subject_id = admin.id, mask = 8 }))
            local planned, err = admin.call("pack_plan", { board_id = h.id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1 })
            test.is_nil(err, steps.detail(err))
            test.eq(planned.pack, "app.pack_catalog:kanban_pack")
            test.eq(schema(owner, h.id).generation, 1)
        end)
        test.it("merges independent local edits and requires explicit decisions for a shared entry", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            assert(admin.call("apply_schema", { declaration = { fields = { { code = "title", form = "text", title = "Local title" },
                { code = "note", form = "text", title = "Local note" } } } }, id))
            local request = { board_id = id, pack = "app.pack_catalog:kanban_next_pack", expected_generation = 3, key = "upgrade" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(#plan.conflicts, 1); test.eq(plan.conflicts[1].path, "fields.title")
            test.eq(field(plan.declaration, "note").title, "Local note")
            local _, conflict = admin.call("pack_apply", request)
            test.eq(conflict:details().code, "pack_conflicts")
            request.resolutions = { ["fields.title"] = "local" }
            test.eq(finish(admin, request).status, "done")
            local result = schema(admin, id)
            test.eq(field(result.declaration, "title").title, "Local title")
            test.eq(field(result.declaration, "note").title, "Local note")
            test.eq(field(result.declaration, "estimate").title, "Estimate")
            test.eq(result.pack.id, "app.pack_catalog:kanban_next_pack")
            test.eq(schema(admin, id).generation, 4)
            local historical = assert(admin.call("get_schema", { generation = 2 }, id))
            test.eq(historical.pack.id, "app.pack_catalog:kanban_pack")
        end)
        test.it("requires a resolution when a shared view changes locally and in the next pack", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            local view = admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views[1]
            assert(admin.call("save_view", { view_id = view.view_id, title = "Local tasks", view = view.view }))
            local request = { board_id = id, pack = "app.pack_catalog:kanban_next_pack", expected_generation = 2, key = "view-upgrade" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(#plan.conflicts, 1); test.eq(plan.conflicts[1].path, "views.all")
            local _, conflict = admin.call("pack_apply", request)
            test.eq(conflict:details().code, "pack_conflicts")
            request.resolutions = { ["views.all"] = "incoming" }
            test.eq(finish(admin, request).status, "done")
            local views = admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views
            test.eq(#views, 1); test.eq(views[1].view_id, view.view_id); test.eq(views[1].title, "Work items")
        end)
        test.it("requires removal through the view contract before dropping a managed view", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, PACK, false))
            local view_id = admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views[1].view_id :: string
            originals[#originals + 1] = assert(registry.get(PACK))
            local incoming = assert(registry.get(PACK))
            incoming.meta.version = "1.1.0"
            incoming.data.views = {}
            put(incoming)
            local request = { board_id = id, pack = PACK, expected_generation = 2, key = "remove-view" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(plan.class, "refused")
            test.eq(plan.refused[1].code, "views.all")
            test.not_nil(plan.migration)
            local _, err = admin.call("pack_apply", request)
            test.eq(err:details().code, "migration_required")
            test.eq(schema(admin, id).pack.version, "1.0.0")
            assert(admin.call("delete_view", { view_id = view_id }))
            steps.deleted(view_id)
            test.eq(finish(admin, request).status, "done")
            local current = schema(admin, id)
            test.eq(current.generation, 3)
            test.eq(current.pack.version, "1.1.0")
            test.eq(current.pack.digest, plan.digest)
            test.eq(#admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views, 0)
        end)
        test.it("proposes state maps without applying them and retains refused migration paths", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, true))
            local request = { board_id = id, pack = "app.pack_catalog:renamed_pack", expected_generation = 2, key = "rename" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(plan.maps.delivery.todo, "ready")
            test.eq(plan.class, "refused"); test.not_nil(plan.migration)
            local _, err = admin.call("pack_apply", request)
            test.eq(err:details().code, "migration_required"); test.eq(schema(admin, id).generation, 2)
            request.maps = { delivery = { todo = "ready" } }
            test.eq(finish(admin, request).status, "done")
            local refused = assert(admin.call("pack_plan", { board_id = id, pack = "app.pack_catalog:invalid_form_pack", expected_generation = 3 }))
            test.eq(refused.class, "refused"); test.not_nil(refused.migration)
        end)
        test.it("removes an upstream policy override through the ordinary declaration defaults", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, "app.pack_catalog:policy_pack", false))
            test.eq(schema(admin, id).declaration.policy.audit_days, 7)
            test.eq(finish(admin, { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 2, key = "clear-policy", starter = false }).status, "done")
            test.is_nil((schema(admin, id).declaration.policy or {}).audit_days)
        end)
        test.it("plans an automation type replacement as refused with a migration path before any commit", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            local request = { board_id = id, pack = "app.pack_catalog:automation_type_pack", expected_generation = 2, key = "replace-type" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(plan.class, "refused"); test.eq(plan.refused[1].what, "automation.type"); test.not_nil(plan.migration)
            local _, err = admin.call("pack_apply", request)
            test.eq(err:details().code, "migration_required"); test.eq(schema(admin, id).generation, 2)
        end)
        test.it("refuses unsupported visibility removal with its migration path before any commit", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, "app.pack_catalog:visibility_pack", false))
            local request = { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 2, key = "remove-visibility" }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(plan.class, "refused"); test.eq(plan.refused[1].what, "visibility.remove"); test.not_nil(plan.migration)
            local _, err = admin.call("pack_apply", request)
            test.eq(err:details().code, "migration_required"); test.eq(schema(admin, id).generation, 2)
        end)
        test.it("replays by key and refuses a different request under the key", function()
            local admin = scoped.admin()
            local id = empty(admin)
            local first = assert(install(admin, id, nil, true, "same"))
            local again = assert(install(admin, id, nil, true, "same"))
            test.eq(again.operation_id, first.operation_id); test.is_true(again.replayed)
            local traced = assert(admin.call("pack_apply", { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1,
                key = "same", starter = true, trace_context = { trace_id = uuid.v4(), run_id = uuid.v4() } }))
            test.eq(traced.operation_id, first.operation_id); test.is_true(traced.replayed)
            test.eq(schema(admin, id).generation, 2); test.eq(assert(admin.call("count", {}, id)).total, 2)
            local _, conflict = install(admin, id, nil, false, "same")
            test.eq(conflict:details().code, "idempotency_conflict")
        end)
        test.it("creates a packed board through the same installation sequence and supports starter opt out", function()
            local admin = scoped.admin()
            local prefix = fixture.fresh_prefix()
            local created = assert(admin.call("create", { idempotency_key = uuid.v4(), title = "Packed", pack = "app.pack_catalog:kanban_pack",
                declaration = { key_prefix = prefix }, starter = false }))
            track(admin, created.board_id)
            steps.pack_done(created.job_id)
            test.eq(assert(admin.call("move_status", { operation_id = created.operation_id }, created.board_id)).status, "done")
            test.eq(schema(admin, created.board_id).pack.id, "app.pack_catalog:kanban_pack")
            test.eq(schema(admin, created.board_id).key_prefix, prefix)
            test.eq(assert(admin.call("count", {}, created.board_id)).total, 0)
        end)
        extension_case("activates required plugins and installs a pipeline gate and automated stage", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, "app.pack_catalog:pipeline_pack", false))
            local result = schema(admin, id)
            test.eq(result.plugins[1].plugin, "app:schema_template")
            test.is_true(result.plugins[1].active)
            test.eq(result.declaration.processes[1].states[2].kind, "gate")
            test.eq(result.declaration.processes[1].states[3].kind, "automated")
        end)
        extension_case("removes an upstream plugin activation without mistaking its stored schema for a local edit", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, "app.pack_catalog:pipeline_pack", false))
            local request = { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 2, key = "remove-plugin", starter = false }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(#plan.conflicts, 0)
            test.eq(#plan.declaration.plugins, 0)
            test.eq(finish(admin, request).status, "done")
            local result = schema(admin, id)
            test.eq(#result.declaration.plugins, 0)
            for _, plugin in ipairs(result.plugins) do test.is_false(plugin.active) end
        end)
        extension_case("merges the same local and upstream plugin activation by its exact manifest id", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            assert(admin.call("apply_schema", { declaration = { plugins = { { use = "app:schema_template" } } } }, id))
            local request = { board_id = id, pack = "app.pack_catalog:pipeline_pack", expected_generation = 3, key = "adopt-plugin", starter = false }
            local plan = assert(admin.call("pack_plan", request))
            test.eq(#plan.conflicts, 0)
            test.eq(#plan.declaration.plugins, 1)
            test.eq(finish(admin, request).status, "done")
            local result = schema(admin, id)
            test.eq(result.plugins[1].plugin, "app:schema_template")
            test.is_true(result.plugins[1].active)
        end)
        extension_case("freezes resolved plugin schema and required initial configuration in the pack owner", function()
            local admin = scoped.admin()
            local id = empty(admin)
            originals[#originals + 1] = assert(registry.get(PACK))
            local changed = assert(registry.get(PACK))
            changed.data.requires = { "app:schema_provider" }
            put(changed)
            originals[#originals + 1] = revision.revise("app:schema_provider", function(described)
                described.config_schema.required = { "extra" }
            end)
            provider.seed(id, { fields = { { code = "frozen_score", form = "int" } }, item_types = { { id = "task", fields = { "frozen_score" } } } })
            probe.set_pause(id, "before_schema")
            local request = { board_id = id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1, key = "frozen", starter = false,
                plugin_configs = { ["app:schema_provider"] = { extra = true } } }
            local started = assert(admin.call("pack_apply", request))
            steps.wait_for_job(started.job_id, function(job): boolean return job.last_error ~= nil end)
            local interrupted = assert(admin.call("move_status", { operation_id = started.operation_id }, id))
            test.eq(interrupted.error_code, "pack_test_interrupted")
            test.eq(tonumber(provider.observe(id).calls), 1)
            provider.seed(id, {}, "offline")
            probe.set_pause(id, "ready")
            steps.pack_done(started.job_id)
            test.eq(schema(admin, id).generation, 2)
            test.not_nil(field(schema(admin, id).compiled, "frozen_score"))
            test.eq(tonumber(provider.observe(id).calls), 1)
        end)
        test.it("resumes an interrupted install from its committed schema under the captured installing identity", function()
            local admin = scoped.admin()
            local id = empty(admin)
            probe.set_pause(id, "paused")
            local started = assert(start(admin, id, nil, true, "interrupted"))
            test.is_true(({ pending = true, running = true })[started.status] == true)
            steps.wait_for_job(started.job_id, function(job): boolean
                return job.last_error ~= nil
            end)
            local interrupted = assert(admin.call("move_status", { operation_id = started.operation_id }, id))
            test.eq(interrupted.status, "running")
            test.eq(interrupted.error_code, "pack_test_interrupted")
            test.eq(schema(admin, id).generation, 2)
            test.eq(schema(admin, id).pack.id, "app.pack_catalog:kanban_pack")
            test.eq(#admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views, 1)
            probe.set_pause(id, "ready")
            steps.wait_for_slot(started.job_id)
            test.eq(assert(admin.call("count", {}, id)).total, 2)
            local resumed = assert(start(admin, id, nil, true, "interrupted"))
            test.eq(resumed.status, "done"); test.is_true(resumed.replayed)
            test.eq(resumed.operation_id, started.operation_id)
            test.eq(resumed.job_id, started.job_id)
            local completed = assert(admin.call("move_status", { operation_id = resumed.operation_id }, id))
            test.eq(completed.status, "done")
            test.eq(completed.processed, completed.total)
            test.eq(#admin.http("POST", "/" .. id .. "/list_views", {}).body.data.views, 1)
            test.eq(resumed.generation, 2)
            test.eq(schema(admin, id).generation, resumed.generation)
            test.eq(assert(admin.call("count", {}, id)).total, 2)
            local automations = assert(component.list_system({ impl_ids = { "app:pack_automation" }, parent_id = id,
                include = { meta = true, private_context = true }, limit = 100 }))
            test.eq(#automations, 1)
            local receipt = assert(component.get_identity_receipt(automations[1].component_id))
            test.eq(receipt.execution_identity.principal.id, admin.id)
            local context = assert(admin.call("attachment_context", { id = id }))
            test.eq(context.traits[1], "app:pack_trait")
        end)
        test.it("refuses a frozen initial install when an item arrives before its schema commits", function()
            local admin = scoped.admin()
            local pack = assert(registry.get("app.pack_catalog:kanban_pack")).data
            local declaration = assert(json.decode(json.encode(pack.schema)))
            declaration.processes = assert(json.decode(json.encode(pack.processes)))
            declaration.key_prefix = fixture.fresh_prefix()
            local h = scoped.board(admin, declaration)
            track(admin, h.id)
            probe.set_pause(h.id, "before_schema")
            local request = { board_id = h.id, pack = "app.pack_catalog:kanban_pack", expected_generation = 1, key = "admission", starter = false }
            local started = assert(admin.call("pack_apply", request))
            steps.wait_for_job(started.job_id, function(job): boolean return job.last_error ~= nil end)
            local locator = { operation_id = started.operation_id }
            test.eq(assert(admin.call("move_status", locator, h.id)).error_code, "pack_test_interrupted")
            steps.create(h, "task", { title = "Arrives after planning" })
            probe.set_pause(h.id, "ready")
            steps.wait_for_slot(started.job_id)
            local refused = assert(admin.call("move_status", locator, h.id))
            test.eq(refused.status, "failed")
            test.eq(refused.error_code, "pack_requires_empty_board")
            local current = schema(admin, h.id)
            test.eq(current.generation, 1)
            test.is_nil(current.pack)
            test.eq(assert(admin.call("count", {}, h.id)).total, 1)
        end)
        test.it("returns bounded fleet pages with a continuation", function()
            local admin = scoped.admin()
            local expected = {}
            for _ = 1, 3 do
                local id = empty(admin)
                assert(install(admin, id, nil, false))
                expected[id] = true
            end
            local after, seen, pages = 0, {}, 0
            repeat
                local response = admin.http("GET", "/api/work/packs/boards?limit=1&after=" .. after)
                test.eq(response.status, 200, json.encode(response.body))
                local page = response.body.data
                test.is_true(#page.boards <= 1)
                for _, board in ipairs(page.boards) do
                    test.is_true(expected[board.board_id])
                    test.is_nil(seen[board.board_id])
                    seen[board.board_id] = true
                end
                after = page.next
                pages = pages + 1
                test.is_true(pages <= 3)
            until not after
            for id in pairs(expected) do test.is_true(seen[id]) end
        end)
        test.it("continues a filtered fleet after an empty page", function()
            local admin = scoped.admin()
            local first, second = empty(admin), empty(admin)
            if first > second then first, second = second, first end
            assert(install(admin, first, "app.pack_catalog:policy_pack", false))
            assert(install(admin, second, PACK, false))
            local url = "/api/work/packs/boards?limit=1&pack=app.pack_catalog%3Akanban_pack"
            local response = admin.http("GET", url)
            test.eq(response.status, 200, json.encode(response.body))
            local page = response.body.data
            test.eq(#page.boards, 0)
            test.not_nil(page.next)
            response = admin.http("GET", url .. "&after=" .. page.next)
            test.eq(response.status, 200, json.encode(response.body))
            page = response.body.data
            test.eq(#page.boards, 1)
            test.eq(page.boards[1].board_id, second)
            test.is_nil(page.next)
        end)
        test.it("lists fleet provenance only for boards administered by the caller", function()
            local admin, member = scoped.admin(), scoped.member()
            local id = empty(admin)
            assert(install(admin, id, nil, false))
            assert(admin.call("grant", { subject_id = member.id, mask = 3 }, id))
            local response = admin.http("GET", "/api/work/packs/boards")
            test.eq(response.status, 200, json.encode(response.body))
            local found = false
            for _, board in ipairs(response.body.data.boards) do if board.board_id == id then
                found = true; test.eq(board.pack, "app.pack_catalog:kanban_pack"); test.is_false(board.outdated)
            end end
            test.is_true(found)
            local hidden = member.http("GET", "/api/work/packs/boards")
            test.eq(hidden.status, 200)
            for _, board in ipairs(hidden.body.data.boards) do test.is_true(board.board_id ~= id) end
        end)
        test.it("marks fleet and schema provenance outdated after a registry upgrade and replays the frozen command", function()
            local admin = scoped.admin()
            local id = empty(admin)
            local first = assert(install(admin, id, nil, false, "frozen"))
            local entry = assert(registry.get("app.pack_catalog:kanban_pack"))
            local original = { id = tostring(entry.id), kind = entry.kind, meta = entry.meta, data = entry.data }
            local changed = assert(json.decode(json.encode(original)))
            changed.meta.version = "1.1.0"
            changed.data.schema.fields[1].title = "Updated title"
            local changes = assert(registry.snapshot()):changes()
            changes:update(changed :: registry.Entry); assert(changes:apply())
            local view = schema(admin, id)
            local fleet = admin.http("GET", "/api/work/packs/boards")
            local replay, rerr = install(admin, id, nil, false, "frozen")
            local restore = assert(registry.snapshot()):changes()
            restore:update(original); assert(restore:apply())
            test.is_true(view.outdated); test.eq(view.pack.version, "1.0.0")
            test.eq(fleet.status, 200)
            local found = false
            for _, board in ipairs(fleet.body.data.boards) do if board.board_id == id then found = true; test.is_true(board.outdated) end end
            test.is_true(found)
            test.is_nil(rerr, steps.detail(rerr)); test.eq(replay.operation_id, first.operation_id)
            test.is_true(replay.replayed); test.eq(schema(admin, id).generation, 2)
        end)
        test.it("keeps installed boards readable when the replacement pack declaration is malformed", function()
            local admin = scoped.admin()
            local id = empty(admin)
            assert(install(admin, id, nil, false, "stored"))
            local entry = assert(registry.get("app.pack_catalog:kanban_pack"))
            local original = { id = tostring(entry.id), kind = entry.kind, meta = entry.meta, data = entry.data }
            local changed = assert(json.decode(json.encode(original)))
            changed.data.starter = nil
            local changes = assert(registry.snapshot()):changes()
            changes:update(changed :: registry.Entry); assert(changes:apply())
            local view, read_err = admin.call("get_schema", {}, id)
            local fleet = admin.http("GET", "/api/work/packs/boards")
            local listing, list_err = admin.call("list_packs", {})
            local restore = assert(registry.snapshot()):changes()
            restore:update(original); assert(restore:apply())
            test.is_nil(read_err, steps.detail(read_err))
            test.is_true(view.outdated); test.eq(view.pack.id, "app.pack_catalog:kanban_pack")
            test.is_nil(list_err, steps.detail(list_err))
            local invalid
            for _, pack in ipairs(listing.packs) do if pack.id == "app.pack_catalog:kanban_pack" then invalid = pack end end
            test.not_nil(invalid.problem)
            test.eq(invalid.problem.code, "invalid_pack")
            test.eq(fleet.status, 200)
            local found = false
            for _, board in ipairs(fleet.body.data.boards) do if board.board_id == id then found = true; test.is_true(board.outdated) end end
            test.is_true(found)
        end)
    end)
end
return { run = test.run_cases(define) }
