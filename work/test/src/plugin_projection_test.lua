-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local events = require("events")
local channel = require("channel")
local time = require("time")
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local json = require("json")
local component = require("component")
local scoped = require("scoped")
local registry = require("registry")
local revision = require("revision")
local clock = require("clock")
local core_prune = require("core_prune")
local operations = require("operations")
local funcs = require("funcs")
local jobs = require("jobs")
type Map = { [string]: unknown }
local PLUGIN = "app:folding_plugin"

local function view(h: fixture.Handle): Map
    local out, err = h.call("get_schema", {})
    assert(not err, steps.detail(err))
    for _, p in ipairs(out.plugins or {}) do if p.plugin == PLUGIN then return p :: Map end end
    return {}
end
local function rows(h: fixture.Handle): { Map }
    local db = assert(sql.get("app:db"))
    local out, err = db:query("SELECT seq, event_type, actor_id, marker, deliveries FROM work_test_plugin_fold WHERE board_id = $1 ORDER BY seq", { h.id })
    db:release()
    assert(not err, steps.detail(err))
    return out :: { Map }
end
local function callbacks(h: fixture.Handle, attachment: string): { Map }
    local db = assert(sql.get("app:db"))
    local out, err = db:query([[SELECT phase FROM work_test_plugin_lifecycle
        WHERE board_id = $1 AND attachment_id = $2 ORDER BY phase]], { h.id, attachment })
    db:release()
    assert(not err, steps.detail(err))
    return out :: { Map }
end
local function drained(h: fixture.Handle, attachment: string)
    local notice = assert(events.subscribe("work.fixture.lifecycle", "teardown." .. attachment))
    if #rows(h) > 0 then
        local inbox = notice:channel()
        local deadline = assert(time.after("8s"))
        channel.select({ inbox:case_receive(), deadline:case_receive() })
    end
    notice:close()
    test.eq(#rows(h), 0, "attachment teardown drains the plugin fold")
end

local function activate(h: fixture.Handle, active: boolean, config: Map?)
    local request: Map = { declaration = { plugins = active and { { use = PLUGIN } } or {} } }
    if config then request.plugin_configs = { [PLUGIN] = config } end
    local _, err = h.call("apply_schema", request)
    assert(not err, steps.detail(err))
end
local function attachments(h: fixture.Handle): { Map }
    local found, err = component.list_system({ impl_ids = { "app:fold_attachment" }, meta = { owner = h.id }, include = { meta = true, private_context = true }, limit = 2 })
    assert(not err, steps.detail(err))
    return (found or {}) :: { Map }
end
local function projection(h: fixture.Handle, kind: string): (string, Map)
    for _, p in ipairs(assert(h.call("plugin_projections", {})).projections) do
        if p.kind == kind then return p.id, assert(json.decode(p.body)) :: Map end
    end
    error("projection is missing: " .. kind)
end

local function lifecycle_jobs(h: fixture.Handle): { Map }
    return assert(jobs.list_owner_jobs({ kind = "component", id = h.id }, { job_type = "kickside.work.jobs:plugins" })) :: { Map }
end

local function attachment_rows(h: fixture.Handle): { Map }
    local db = assert(sql.get("app:db"))
    local found, err = db:query("SELECT plugin, lifecycle, progress, revision, applied_revision FROM kickside_work_plugin WHERE board_id = $1 ORDER BY plugin", { h.id })
    db:release()
    assert(not err, steps.detail(err))
    return found :: { Map }
end

local function unchanged_rows(h: fixture.Handle, before: { Map })
    local after = attachment_rows(h)
    test.eq(#after, #before)
    for i, row in ipairs(before) do
        for field, value in pairs(row) do test.eq(after[i][field], value, "lifecycle row " .. field) end
    end
end

local function plugin_view(h: fixture.Handle, id: string, method: string): Map
    for _, entry in ipairs(assert(h.call(method, {})).plugins) do
        if entry.plugin == id then return entry :: Map end
    end
    error("plugin is missing: " .. id)
end

local function covered(h: fixture.Handle, plugin: string, kind: string, seq: integer?, deadline: time.Time?): Map
    local result, err = h.call("contract_request", {
        contract = "kickside.core:threads", method = "catch_up_projection",
        value = { thread_id = h.id, kind = kind, projection_key = "kickside.work.plugin:" .. plugin,
            target_seq = seq, max_ticks = 40,
            deadline = deadline and deadline:format("2006-01-02T15:04:05.000000000Z") },
    })
    assert(result and result.done, steps.detail(err))
    return result :: Map
end

local function ready(h: fixture.Handle, parked: boolean): Map
    local deadline = time.now():utc():add(60 * time.SECOND)
    steps.wait_for("plugin projection registration", function(): boolean
        return view(h).lifecycle.state == "ready"
    end, deadline)
    local kind = "app:item_fold"
    if parked then
        local current = view(h).projections[kind]
        if not current.parked then
            local result, err = h.call("contract_request", {
                contract = "kickside.core:threads", method = "catch_up_projection",
                value = { thread_id = h.id, kind = kind, projection_key = "kickside.work.plugin:" .. PLUGIN, max_ticks = 40,
                    deadline = deadline:format("2006-01-02T15:04:05.000000000Z") },
            })
            test.is_nil(result)
            test.not_nil(err)
        end
    else
        covered(h, PLUGIN, kind, nil, deadline)
    end
    local state = view(h).projections[kind]
    test.eq(state.parked, parked)
    if not parked then test.is_true(not state.bootstrapping and state.last_seq > 0) end
    return state :: Map
end

local function credential_attachment(id: string): Map
    local db = assert(sql.get("app:db"))
    local rows, err = db:query([[SELECT c.parent_id, c.private_context, c.encrypted_secrets, c.secrets_generation, m.value AS owner
        FROM kickside_components c JOIN kickside_component_meta m ON m.component_id = c.component_id AND m.key = 'owner'
        WHERE c.component_id = $1]], { id })
    db:release()
    assert(not err, steps.detail(err))
    return assert(rows and rows[1]) :: Map
end

local function define()
    test.describe("declared plugin projections", function()
        local original: registry.Entry?
        local custody: registry.Entry?
        test.after_each(function()
            operations.cleanup()
            if original then
                local changes = assert(registry.snapshot()):changes()
                if registry.get(original.id) then changes:update(original) else changes:create(original) end
                if custody then changes:update(custody) end
                assert(changes:apply())
                original = nil
                custody = nil
            end
        end)

        local function settle_lifecycle(h: fixture.Handle, trigger: () -> (), committed: (() -> boolean)?)
            local previous = lifecycle_jobs(h)[1]
            local sequence = previous and previous.execution_seq or 0
            trigger()
            local job = assert(lifecycle_jobs(h)[1], "the board plugin job is enrolled")
            steps.wait_for_job(job.id :: string, function(current): boolean
                return current.execution_seq > sequence and current.status == "pending" and current.scheduled_at == nil
                    and (not committed or committed())
            end, "8s")
        end

        local function updated_projection(h: fixture.Handle, kind: string, revision: integer, trigger: () -> ())
            settle_lifecycle(h, trigger, function()
                local state = view(h).projections[kind]
                if not state or state.error then return false end
                local _, body = projection(h, kind)
                return body.worker_config.revision == revision
            end)
            local caught = steps.call(h, "contract_request", { contract = "kickside.core:threads", method = "catch_up_projection",
                value = { thread_id = h.id, kind = kind, projection_key = "kickside.work.plugin:" .. PLUGIN } })
            test.is_true(caught.done)
            local state = view(h).projections[kind]
            test.is_false(state.bootstrapping)
            test.is_true(state.last_seq > 0)
            local _, body = projection(h, kind)
            test.eq(body.worker_config.revision, revision)
        end

        local function revise(id: string, update: (Map) -> ())
            local previous = revision.revise(id, update)
            original = original or previous
        end

        local function replace_projection()
            original = revision.revise(PLUGIN, function(meta)
                meta.capabilities.projections = { { kind = "app:updated_fold", worker = "app:plugin_projection_worker", input = "state" } }
                meta.capabilities.scopes[1].projection = "app:updated_fold"
                meta.capabilities.search_resolvers[1].projection = "app:updated_fold"
            end, true)
        end

        test.it("reports a changed describe as stale without touching lifecycle rows or jobs", function()
            local h = fixture.board()
            activate(h, true)
            ready(h, false)
            local before = attachment_rows(h)
            local enrolled = lifecycle_jobs(h)
            replace_projection()
            test.eq(view(h).lifecycle.state, "stale")
            unchanged_rows(h, before)
            local after = lifecycle_jobs(h)
            test.eq(#after, #enrolled)
            test.eq(after[1].execution_seq, enrolled[1].execution_seq)
            test.eq(after[1].wake_control_pending, enrolled[1].wake_control_pending)
        end)

        test.it("reconciles an existing attachment on the next board command", function()
            local h = fixture.board()
            activate(h, true, { marker = "saved" })
            steps.create(h, "task")
            ready(h, false)
            local attachment = view(h).attachment_id
            replace_projection()
            updated_projection(h, "app:updated_fold", 1, function() steps.create(h, "task") end)
            local _, body = projection(h, "app:updated_fold")
            test.eq(body.worker_config.attachment_id, attachment)
            test.eq(body.worker_config.config.marker, "saved")
            for _, p in ipairs(assert(h.call("plugin_projections", {})).projections) do
                test.is_true(p.kind ~= "app:item_fold")
            end
        end)

        test.it("records a describe failure on a board command and reconciles when describe recovers", function()
            local h = scoped.board(scoped.admin())
            activate(h, true)
            ready(h, false)
            local id = "app:describe_folding_plugin"
            original = assert(registry.get(id))
            local broken = assert(registry.get(id))
            broken.data = { method = "describe", source = [[return { describe = function()
                return nil, errors.new({ kind = errors.UNAVAILABLE, message = "plugin unavailable",
                    details = { code = "fixture_describe_unavailable" } })
            end }]] }
            local changes = assert(registry.snapshot()):changes()
            changes:update(broken)
            assert(changes:apply())

            local item = steps.create(h, "task", { title = "Work continues" })
            changes = assert(registry.snapshot()):changes()
            changes:update(original)
            assert(changes:apply())
            original = nil
            local lifecycle = view(h).lifecycle
            test.eq(lifecycle.state, "failed", "the command records the failure after describe is available again")
            test.eq(lifecycle.error.code, "fixture_describe_unavailable")
            test.eq(assert(steps.get(h, item)).item.values.title, "Work continues")

            settle_lifecycle(h, function()
                steps.call(h, "bulk", { key = "reconcile-empty-bulk",
                    query = { where = { field = "estimate", op = "eq", value = 999 } },
                    ops_template = { { op = "set", values = { title = "Reconciled" } } } })
            end, function() return view(h).lifecycle.state == "ready" end)
        end)

        test.it("boots one sweep and enrolls only boards with changed descriptions", function()
            local changed, unchanged = fixture.board(), fixture.board()
            if unchanged.id > changed.id then changed, unchanged = unchanged, changed end
            activate(changed, true)
            ready(changed, false)
            settle_lifecycle(unchanged, function()
                steps.call(unchanged, "apply_schema", { declaration = { plugins = { { use = "app:work_plugin" } } } })
            end)
            local before = attachment_rows(unchanged)
            local baseline = lifecycle_jobs(unchanged)
            replace_projection()
            updated_projection(changed, "app:updated_fold", 1, function()
                local result, err = funcs.call("kickside.work.jobs:plugins_boot")
                assert(result and not err, steps.detail(err))
                local job = assert(jobs.get_job(result.id))
                test.eq(job.job_type, "kickside.work.jobs:plugins_reconcile")
                test.is_false(job.slot)
            end)
            unchanged_rows(unchanged, before)
            local after = lifecycle_jobs(unchanged)
            test.eq(#after, #baseline)
            test.eq(after[1].execution_seq, baseline[1].execution_seq)
        end)

        test.it("lets a board admin resync an active plugin through HTTP", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            activate(h, true, { marker = "saved" })
            ready(h, false)
            local id = projection(h, "app:item_fold")
            local path = admin.route(h.id, "configure_plugin")
            test.eq(member.http("POST", path, { plugin = PLUGIN }).status, 403)
            local reply = admin.http("POST", path, { plugin = PLUGIN })
            test.eq(reply.status, 200, reply.raw)
            test.eq(reply.body.data.attachment_id, view(h).attachment_id)
            local seq = reply.body.data.seq :: integer
            covered(h, PLUGIN, "app:item_fold", seq)
            local after, body = projection(h, "app:item_fold")
            test.eq(after, id)
            test.eq(body.worker_config.config.marker, "saved")
        end)

        test.it("refuses an unknown manifest interface before loading its declarations", function()
            local h = fixture.board()
            local plugin = "app:event_projection_plugin"
            revise(plugin, function(meta) meta.interface_version = 2; meta.attachment = "app:missing_attachment" end)
            local result, err = h.call("apply_schema", { declaration = { plugins = { { use = plugin } } } })
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(assert(err):details().code, "plugin_interface_version_unsupported")
            test.eq(plugin_view(h, plugin, "schema_options").problem.code, "plugin_interface_version_unsupported")
        end)

        test.it("refuses an uninstalled component kind even when the custody manifest names it", function()
            local h = scoped.board(scoped.admin())
            local plugin = "app:event_projection_plugin"
            local missing = "app:missing_attachment"
            revise(plugin, function(description) description.attachment = missing end)
            custody = assert(registry.get("app:event_projection_plugin_custody"))
            local declaration = assert(registry.get(custody.id))
            declaration.meta.attachment = missing
            local changes = assert(registry.snapshot()):changes()
            changes:update(declaration)
            assert(changes:apply())
            local change = { declaration = { plugins = { { use = plugin } } } }
            test.not_nil(steps.call(h, "plan_schema", change))
            settle_lifecycle(h, function() steps.call(h, "apply_schema", change) end)
            local failed = plugin_view(h, plugin, "get_schema")
            test.eq(failed.lifecycle.state, "failed")
            test.eq(failed.lifecycle.error.kind, errors.INVALID)
            test.eq(failed.lifecycle.error.code, "plugin_invalid")
        end)

        test.it("requires a custody manifest in the plugin description", function()
            local h = scoped.board(scoped.admin())
            local plugin = "app:event_projection_plugin"
            revise(plugin, function(description) description.manifest = nil end)
            local before = steps.call(h, "get_schema", {}).generation
            local result, err = h.call("apply_schema", { declaration = { plugins = { { use = plugin } } } })
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(assert(err):details().code, "plugin_invalid")
            test.eq(steps.call(h, "get_schema", {}).generation, before)
        end)

        test.it("replays each selected retained patch with its producing schema generation", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            local plugin, kind = "app:event_projection_plugin", "app:event_fold"
            local item = steps.create(h, "task", { title = "before replay" })
            local first_generation = assert(h.call("get_schema", {})).generation
            steps.one(h, { op = "set", item = item, values = { title = "outside replay window" } })
            steps.one(h, { op = "set", item = item, values = { title = "first retained edit" } })
            local first_seq = assert(steps.get(h, item)).item.updated_seq
            assert(h.call("apply_schema", { declaration = { key_prefix = fixture.fresh_prefix() } }))
            local second_generation = assert(h.call("get_schema", {})).generation
            test.eq(second_generation, first_generation + 1)
            steps.one(h, { op = "set", item = item, values = { title = "second retained edit" } })
            local second_seq = assert(steps.get(h, item)).item.updated_seq
            revise(plugin, function(meta)
                meta.capabilities.projections[1].start_seq = first_seq
                meta.capabilities.projections[1].events = { "kickside.work.events:item.changed" }
            end)
            local applied = assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } } }))
            local deadline = time.now():utc():add(60 * time.SECOND)
            steps.wait_for("event projection registration", function(): boolean
                return plugin_view(h, plugin, "get_schema").lifecycle.state == "ready"
            end, deadline)
            covered(h, plugin, kind, applied.seq, deadline)
            local id, body = projection(h, kind)
            local patches = body.patches or {}
            test.eq(#patches, 2)
            test.eq(patches[1].seq, first_seq)
            test.eq(patches[1].schema_generation, first_generation)
            test.eq(patches[2].seq, second_seq)
            test.eq(patches[2].schema_generation, second_generation)
            test.eq(plugin_view(h, plugin, "get_schema").projections[kind].start_seq, first_seq)
            assert(h.call("plugin_sync", {}))
            steps.wait_for("unchanged event registration converges", function(): boolean
                return plugin_view(h, plugin, "get_schema").lifecycle.state == "ready"
            end)
            local after_id, after = projection(h, kind)
            test.eq(after_id, id)
            test.eq(#after.patches, 2)
        end)

        test.it("records a typed gap when the requested start has been pruned", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            local plugin, kind = "app:event_projection_plugin", "app:event_fold"
            local item = steps.create(h, "task")
            local item_seq = assert(steps.get(h, item)).item.updated_seq :: integer
            local db = assert(sql.get("app:db"))
            local boundary = assert(core_prune.prune_thread(db, h.id, { cutoff = clock.offset(86400, time.now()) }))
            db:release()
            local pruned = boundary.max_pruned_seq
            test.is_true(pruned >= item_seq)
            revise(plugin, function(meta) meta.capabilities.projections[1].start_seq = pruned end)
            assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } } }))
            steps.wait_for("event projection registration settles", function(): boolean
                return plugin_view(h, plugin, "get_schema").lifecycle.state ~= "pending"
            end)
            local failed = plugin_view(h, plugin, "get_schema").lifecycle
            test.eq(failed.state, "failed")
            test.eq(failed.error.kind, errors.CONFLICT)
            test.eq(failed.error.code, "plugin_projection_gap")
            test.eq(failed.error.floor, pruned + 1)
            for _, p in ipairs(assert(h.call("plugin_projections", {})).projections) do test.is_true(p.kind ~= kind) end

            revise(plugin, function(meta) meta.capabilities.projections[1].start_seq = pruned + 1 end)
            assert(h.call("plugin_sync", {}))
            steps.wait_for("the first retained sequence is accepted", function(): boolean
                return plugin_view(h, plugin, "get_schema").lifecycle.state == "ready"
            end)
            test.eq(plugin_view(h, plugin, "get_schema").projections[kind].start_seq, pruned + 1)
        end)

        test.it("attaches once before the first feed and detaches before draining the fold", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            steps.create(h, "task")
            updated_projection(h, "app:item_fold", 1, function() activate(h, true, { marker = "lifecycle-proof" }) end)
            local state = view(h)
            test.eq(rows(h)[1].marker, "lifecycle-proof")
            test.eq(covered(h, PLUGIN, "app:item_fold", state.projections["app:item_fold"].last_seq).ticks, 0)

            settle_lifecycle(h, function() steps.call(h, "plugin_sync", {}) end)
            test.eq(view(h).lifecycle.state, "ready")
            local proof = callbacks(h, state.attachment_id :: string)
            test.eq(#proof, 1)
            test.eq(proof[1].phase, "attached")

            activate(h, false)
            drained(h, state.attachment_id :: string)
            drained(h, state.attachment_id :: string)
        end)

        test.it("keeps the attachment pending while its component kind is uninstalled", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            steps.create(h, "task")
            activate(h, true, { marker = "lifecycle-proof-held" })
            ready(h, false)
            local attachment = view(h).attachment_id :: string
            original = assert(registry.get("app:fold_attachment"))
            local changes = assert(registry.snapshot()):changes()
            changes:delete(original.id)
            assert(changes:apply())

            settle_lifecycle(h, function() activate(h, false) end)
            local pending = view(h)
            test.eq(pending.active, false)
            test.eq(pending.lifecycle.state, "pending")
            test.eq(pending.lifecycle.error.code, "plugin_cleanup_unavailable")
            local found = assert(component.list_system({ component_ids = { attachment }, limit = 1 }))
            test.eq(#found, 1)
            test.is_nil(found[1].deleting_at)
            for _, entry in ipairs(assert(h.call("plugin_projections", {})).projections) do
                test.is_true(entry.projection_key ~= "kickside.work.plugin:" .. PLUGIN)
            end

            changes = assert(registry.snapshot()):changes()
            changes:create(original)
            assert(changes:apply())
            original = nil
            local detached = assert(events.subscribe("work.fixture.lifecycle", "detached." .. attachment))
            steps.call(h, "plugin_sync", {})
            if #callbacks(h, attachment) == 1 then
                local inbox = detached:channel()
                local deadline = assert(time.after("8s"))
                local selected = channel.select({ inbox:case_receive(), deadline:case_receive() })
                test.eq(selected.channel, inbox, "the leased detach callback reaches the gate")
            end
            detached:close()
            test.eq(#rows(h), 1, "teardown waits for the detached callback to return")
            assert(events.send("work.fixture.lifecycle", "release." .. attachment, attachment))
            drained(h, attachment)
            local proof = callbacks(h, attachment)
            test.eq(#proof, 2)
            test.eq(proof[2].phase, "detached")
        end)

        test.it("detaches an active plugin after a valid manifest revision requires new config", function()
            local h = fixture.board()
            activate(h, true)
            ready(h, false)
            local attachment = view(h).attachment_id :: string
            local found = assert(component.list_system({ component_ids = { attachment }, limit = 1 }))
            test.eq(#found, 1)

            revise(PLUGIN, function(described) described.config_schema.required = { "marker" } end)
            local active = view(h)
            test.eq((active.lifecycle :: Map).error.code, "plugin_config_invalid")

            settle_lifecycle(h, function() activate(h, false) end)
            local inactive = view(h)
            test.eq(inactive.active, false)
            test.eq((inactive.lifecycle :: Map).state, "ready", json.encode(inactive.lifecycle))
            steps.deleted(attachment)
            for _, projection in ipairs(assert(h.call("plugin_projections", {})).projections) do
                test.is_true(projection.projection_key ~= "kickside.work.plugin:" .. PLUGIN)
            end
        end)
        test.it("refreshes state projection snapshots after the board key prefix changes", function()
            local h = fixture.board()
            local id = steps.create(h, "task")
            activate(h, true)
            ready(h, false)
            local request: Map = { plugin = PLUGIN, kind = "app:item_fold" }
            local first = assert(h.call("projection_feed_probe", request))
            test.eq(#first.changes, 1)
            test.eq(first.changes[1].key, h.prefix .. "-1")
            test.is_true(first.done)
            request.token = first.token

            local prefix = fixture.fresh_prefix()
            assert(h.call("apply_schema", { declaration = { key_prefix = prefix } }))
            test.eq(assert(steps.get(h, id)).item.key, prefix .. "-1")
            local page = assert(h.call("projection_feed_probe", request))
            test.eq(#page.changes, 1, "state feed advanced without updating the item's key")
            test.eq(page.changes[1].key, prefix .. "-1")
        end)
        test.it("distinguishes restorable trash from purged items in the plugin feed", function()
            local h = fixture.board()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 0, tombstone_days = 30 } } }))
            local item = steps.create(h, "task", { title = "Capacity owner" })
            activate(h, true)
            ready(h, false)
            local request = { plugin = PLUGIN, kind = "app:item_fold" }
            local first = assert(h.call("projection_feed_probe", request))
            test.eq(first.changes[1].life, "live")
            test.eq(steps.one(h, { op = "delete", item = item }).status, "applied")
            request.token = first.token
            local trashed = assert(h.call("projection_feed_probe", request))
            test.eq(trashed.changes[1].life, "trashed")
            test.eq(steps.one(h, { op = "restore", item = item }).status, "applied")
            request.token = trashed.token
            local restored = assert(h.call("projection_feed_probe", request))
            test.eq(restored.changes[1].life, "live")
            test.eq(steps.one(h, { op = "delete", item = item }).status, "applied")
            steps.retention_sweep(function()
                assert(h.call("settle", {}))
                return steps.count_rows("kickside_work_item", h.id, " AND life = 'purged'") == 1
            end)
            request.token = restored.token
            local purged = assert(h.call("projection_feed_probe", request))
            test.eq(purged.changes[1].life, "purged")
        end)
        test.it("distinguishes a moved item from a purge in the source feed", function()
            local h, target = operations.board(), operations.board()
            operations.grant(h, target)
            operations.gate(h, true)
            local item = steps.create(h, "task")
            activate(h, true)
            ready(h, false)
            local request = { plugin = PLUGIN, kind = "app:item_fold" }
            local first = assert(h.call("projection_feed_probe", request))
            operations.moved(h, operations.move_request(target, item, "feed-move"))
            request.token = first.token
            local source = assert(h.call("projection_feed_probe", request))
            test.eq(source.changes[1].item_id, item)
            test.eq(source.changes[1].life, "moved")
            test.eq(source.changes[1].op, "delete")
            test.is_nil(source.changes[1].values)
        end)

        test.it("registers state projections without raw board events", function()
            local h = fixture.board()
            activate(h, true)
            local item = steps.create(h, "task", { title = "before convergence" })
            ready(h, false)
            local configured = assert(h.call("configure_plugin", { plugin = PLUGIN, config = {} }))
            covered(h, PLUGIN, "app:item_fold", configured.seq)
            local before = ready(h, false)
            local _, body = projection(h, "app:item_fold")
            test.is_true(body.worker_config.start_seq < configured.seq)
            test.eq(body.meta.worker_input_mode, "cursor_only")
            test.eq(body.observed_mode, "cursor_only")
            test.is_false(body.received_events)

            steps.one(h, { op = "set", item = item, values = { title = "after convergence" } })
            covered(h, PLUGIN, "app:item_fold")
            test.eq(#rows(h), 2)
            test.is_true(view(h).projections["app:item_fold"].last_seq > before.last_seq)
            local _, latest = projection(h, "app:item_fold")
            test.eq(latest.observed_mode, "cursor_only")
            test.is_false(latest.received_events)
            test.eq(tonumber(rows(h)[1].deliveries), 1)
        end)

        test.it("delivers declared events and advances past unselected facts", function()
            local h = fixture.board()
            local plugin = "app:event_projection_plugin"
            local kind = "app:event_fold"
            steps.create(h, "task", { title = "before subscription" })
            assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } } }))
            local item = steps.create(h, "task", { title = "selected" })
            local seq = assert(steps.get(h, item)).item.updated_seq
            local deadline = time.now():utc():add(60 * time.SECOND)
            steps.wait_for("event projection registration", function(): boolean
                return plugin_view(h, plugin, "get_schema").lifecycle.state == "ready"
            end, deadline)
            covered(h, plugin, kind, seq, deadline)
            local _, body = projection(h, kind)
            test.eq(body.meta.worker_input_mode, "prefetch_events")
            test.eq(body.observed_mode, "prefetch_events")
            test.eq(#body.delivered, 1)
            test.eq(body.delivered[1], "kickside.work.events:item.created")
            steps.one(h, { op = "set", item = item, values = { title = "unselected" } })
            local later = assert(steps.get(h, item)).item.updated_seq
            covered(h, plugin, kind, later)
            local _, after = projection(h, kind)
            test.eq(#after.delivered, 1)
            test.eq(after.delivered[1], body.delivered[1])
        end)

        test.it("dispatches native state workers on idle member boards and follows changes and deletes", function()
            local member = scoped.member()
            local h = fixture.board({ actor = member.actor })
            test.eq(assert(component.get_identity_receipt(h.id)).principal.id, member.id)
            local item = steps.create(h, "task", { title = "before activation" })
            steps.create(h, "task", { title = "another existing item" })
            activate(h, true)
            local dispatched = ready(h, false)
            test.is_false(dispatched.parked, tostring(dispatched.error))
            test.eq(#rows(h), 2)
            for _, row in ipairs(rows(h)) do test.eq(row.actor_id, member.id) end
            steps.one(h, { op = "set", item = item, values = { title = "after activation" } })
            covered(h, PLUGIN, "app:item_fold")
            test.eq(#rows(h), 3)
            steps.one(h, { op = "delete", item = item })
            covered(h, PLUGIN, "app:item_fold")
            test.eq(#rows(h), 4)
            test.eq(rows(h)[4].event_type, "delete")
            local out, denied = member.call("direct", { target = "app:plugin_projection_worker", input = {} })
            test.is_nil(out); test.eq(denied:kind(), errors.PERMISSION_DENIED)
            assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = true } }))
            local parked = ready(h, true)
            test.is_true(parked.parked); test.not_nil(parked.error)
        end)
        test.it("answers installed options and active admission through the host contract", function()
            local h = fixture.board()
            local options = assert(h.call("contract_request", { contract = "kickside.work:board", method = "schema_options", value = { board_id = h.id } }))
            local found, malformed
            for _, plugin in ipairs(options.plugins) do
                if plugin.plugin == PLUGIN then found = plugin end
                if plugin.plugin == "app:missing_worker_plugin" then malformed = plugin end
            end
            test.not_nil(found); test.is_true(found.installed); test.eq(found.active, false)
            test.not_nil(found.config_schema)
            test.is_true(malformed.installed); test.is_nil(malformed.problem)
            local _, inactive = h.call("contract_request", { contract = "kickside.work:board", method = "plugin_context", value = { board_id = h.id, plugin = PLUGIN } })
            test.not_nil(inactive); test.eq(inactive:kind(), errors.NOT_FOUND); test.eq(inactive:details().code, "plugin_inactive")
            activate(h, true, { marker = "configured" })
            local context = assert(h.call("contract_request", { contract = "kickside.work:board", method = "plugin_context", value = { board_id = h.id, plugin = PLUGIN } }))
            test.eq(context.config.marker, "configured")
            test.not_nil(context.attachment_id); test.not_nil(context.lifecycle); test.not_nil(context.projections)
            test.is_nil(context.use); test.is_nil(context.projection)
        end)
        test.it("returns the plugin board read stamp and effective access", function()
            local h = fixture.board()
            activate(h, true, { marker = "configured" })
            steps.create(h, "task")
            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local request = { contract = "kickside.work:board", method = "plugin_context", value = { board_id = h.id, plugin = PLUGIN } }
            local schema = assert(reader.call("get_schema", {}, h.id))
            local context = assert(reader.call("contract_request", request))
            test.eq(context.as_of, schema.as_of)
            test.eq(context.generation, schema.generation)
            test.is_true(context.access.read)
            test.is_false(context.access.write)
            test.is_false(context.access.delete)
            test.is_false(context.access.admin)
            local owner = assert(h.call("contract_request", request))
            test.is_true(owner.access.read)
            test.is_true(owner.access.write)
            test.is_true(owner.access.delete)
            test.is_true(owner.access.admin)
        end)
        test.it("bootstraps state, follows, removes cursor and attachment, and rebuilds on reactivation", function()
            local h = fixture.board()
            local item = steps.create(h, "task", { title = "before activation" })
            local admin, id = fixture.user(h)
            assert(h.call("grant", { subject_id = id, mask = 15 }))
            assert(admin("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))
            ready(h, false)
            test.eq(#attachments(h), 1)
            test.eq(attachments(h)[1].private_context.board_id, h.id)
            test.eq(#rows(h), 1)
            test.eq(rows(h)[1].event_type, "upsert")
            test.eq(rows(h)[1].actor_id, h.actor:id())
            test.eq(view(h).lifecycle.state, "ready")
            steps.one(h, { op = "set", item = item, values = { title = "after activation" } })
            covered(h, PLUGIN, "app:item_fold")
            test.eq(#rows(h), 2)
            test.eq(rows(h)[2].event_type, "upsert")
            local attachment = view(h).attachment_id :: string
            activate(h, false)
            steps.plugins_settled(h)
            steps.deleted(attachment, "attachment teardown")
            test.eq(#attachments(h), 0)
            test.eq(view(h).active, false)
            test.is_nil(view(h).projections["app:item_fold"])
            local listing = assert(h.call("plugin_projections", {}))
            for _, p in ipairs(listing.projections) do test.is_true(p.kind ~= "app:item_fold") end
            local historical = assert(h.call("get_schema", { generation = 2 }))
            test.eq(historical.plugins[1].plugin, PLUGIN)
            test.is_nil(historical.plugins[1].projections["app:item_fold"])
            steps.create(h, "task", { title = "while inactive" })
            test.eq(#rows(h), 0)
            activate(h, true)
            ready(h, false)
            test.eq(#rows(h), 2)
            test.eq(#attachments(h), 1)
        end)

        test.it("converges a credential-bearing root attachment under board custody", function()
            local admin, member = scoped.admin(), scoped.member()
            local board = scoped.board(admin)
            local plugin = "app:credential_plugin"
            local activation = { declaration = { plugins = { { use = plugin } } },
                plugin_configs = { [plugin] = { marker = "first" } } }
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            local denied, deny_err = member.call("apply_schema", activation, board.id)
            test.is_nil(denied)
            test.eq(assert(deny_err):kind(), errors.PERMISSION_DENIED)
            assert(board.call("grant", { subject_id = member.id, mask = 15 }))
            local applied, apply_err = member.call("apply_schema", activation, board.id)
            assert(applied, steps.detail(apply_err))

            local function ready_attachment(marker: string): string
                local attachment_id: string?
                steps.wait_for("credential attachment is configured", function(): boolean
                    local status = plugin_view(board, plugin, "get_schema")
                    if status.lifecycle.state == "failed" then error(json.encode(status.lifecycle), 0) end
                    if status.lifecycle.state == "ready" and status.config.marker == marker then
                        attachment_id = status.attachment_id :: string
                    end
                    return attachment_id ~= nil
                end)
                return assert(attachment_id)
            end
            local attachment_id = ready_attachment("first")
            local initial = credential_attachment(attachment_id)
            test.eq(initial.owner, board.id)
            test.is_nil(initial.parent_id)
            test.eq(tonumber(initial.secrets_generation), 1)
            test.not_nil(initial.encrypted_secrets)
            local context = assert(json.decode(initial.private_context :: string))
            test.eq(context.board_id, board.id)
            test.eq(context.plugin, plugin)
            test.eq(context._execution_identity.principal.id, admin.id)

            local secret = "work-synthetic-credential"
            local updated, update_err = admin.call("component_update",
                { { type = "PATCH_CONTEXT", payload = { patch = { api_key = secret } } } }, attachment_id)
            assert(updated, steps.detail(update_err))
            local stored = credential_attachment(attachment_id)
            test.eq(tonumber(stored.secrets_generation), 2)
            test.is_nil((string.find(stored.private_context :: string, secret, 1, true)))
            assert(board.call("configure_plugin", { plugin = plugin, config = { marker = "second" } }))
            test.eq(ready_attachment("second"), attachment_id)
            local reconfigured = credential_attachment(attachment_id)
            test.eq(reconfigured.owner, board.id)
            test.eq(reconfigured.encrypted_secrets, stored.encrypted_secrets)
            test.eq(tonumber(reconfigured.secrets_generation), 2)

            assert(board.call("apply_schema", { declaration = { plugins = {} } }))
            steps.wait_for("credential plugin deactivation", function(): boolean
                local status = plugin_view(board, plugin, "get_schema")
                assert(status.lifecycle.state ~= "failed", json.encode(status.lifecycle))
                return status.active == false and status.lifecycle.state == "ready"
            end)
            steps.deleted(attachment_id, "deactivated credential attachment deletion")
            assert(board.call("apply_schema", activation))
            local reactivated = ready_attachment("first")
            test.is_true(reactivated ~= attachment_id)
            steps.delete_with_attachment(board, reactivated)
        end)

        test.it("bootstraps live items after their source events expire", function()
            local h = fixture.board()
            steps.create(h, "task", { title = "Durable item" })
            local db = assert(sql.get("app:db"))
            assert(db:execute("DELETE FROM kickside_event WHERE thread_id=$1", { h.id })); db:release()
            activate(h, true)
            ready(h, false)
            test.eq(#rows(h), 1)
            test.eq(rows(h)[1].event_type, "upsert")
        end)
        test.it("bounds feed pages and keeps bootstrap and registration in the opaque token", function()
            local h = fixture.board()
            local ops: { Map } = {}
            for _ = 1, 200 do ops[#ops + 1] = { op = "create", type = "task", values = {} } end
            assert(h.call("apply", { ops = ops }))
            local tail: { Map } = {}
            for _ = 1, 5 do tail[#tail + 1] = { op = "create", type = "task", values = {} } end
            assert(h.call("apply", { ops = tail }))
            local _, inactive = h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold" })
            test.eq(inactive:kind(), errors.PERMISSION_DENIED); test.eq(inactive:details().code, "plugin_projection_binding")
            activate(h, true)
            ready(h, false)
            local first = assert(h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold" }))
            test.eq(#first.changes, 200); test.is_false(first.done); test.is_true(first.bootstrap)
            test.not_nil(first.attachment_id); test.not_nil(first.config)
            local second = assert(h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = first.token }))
            test.eq(#second.changes, 5); test.is_true(second.done); test.is_true(second.bootstrap)
            local third = assert(h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = second.token }))
            test.eq(#third.changes, 0); test.is_true(third.done); test.is_false(third.bootstrap)
            local _, malformed = h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = "malformed" })
            test.eq(malformed:kind(), errors.INVALID)
            local _, undeclared = h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:other", attachment_id = first.attachment_id })
            test.eq(undeclared:kind(), errors.PERMISSION_DENIED); test.eq(undeclared:details().code, "plugin_projection_binding")
            local reader = fixture.user(h)
            local _, denied = reader("events", {})
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
            local other = fixture.board()
            activate(other, true); ready(other, false)
            local _, foreign = other.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = second.token })
            test.eq(foreign:kind(), errors.INVALID)
            local _, foreign_attachment = other.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", attachment_id = first.attachment_id })
            test.eq(foreign_attachment:details().code, "plugin_projection_binding")
            local _, foreign_registration = other.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold",
                projection_id = projection(h, "app:item_fold") })
            test.eq(foreign_registration:details().code, "plugin_projection_binding")
            local db = assert(sql.get("app:db"))
            assert(db:execute("UPDATE kickside_work_board SET tombstone_floor_seq = applied_seq WHERE board_id=$1", { h.id }))
            db:release()
            local reset = assert(h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = first.token }))
            test.is_true(reset.bootstrap); test.eq(#reset.changes, 200); test.is_false(reset.done)
            test.eq(#rows(h), 205)
        end)
        test.it("keeps restricted projection pages off the caller read surface", function()
            local owner = scoped.admin()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[7] = { code = "level", form = "text", index = "key" }
            declaration.item_types[3].fields[4] = "level"
            declaration.visibility = { field = "level", levels = {
                { id = "internal", holders = { { user = owner.id } } },
            } }
            local h = scoped.board(owner, declaration)
            local reader, reader_id = fixture.user(h, "member")
            assert(h.call("grant", { subject_id = reader_id, mask = 1 }))
            local hidden = steps.create(h, "task", { level = "internal" })
            activate(h, true)
            ready(h, false)
            local request: Map = { plugin = PLUGIN, kind = "app:item_fold", board_id = h.id }
            local first = assert(h.call("projection_feed_probe", request))
            test.eq(first.changes[1].item_id, hidden)
            test.is_nil(first.token:find(hidden, 1, true))
            local _, body = projection(h, "app:item_fold")
            test.is_nil(body.token:find(hidden, 1, true))
            for _, caller in ipairs({ reader, h.call }) do
                local feed_request = { board_id = h.id, plugin = PLUGIN, kind = "app:item_fold",
                    attachment_id = first.attachment_id, projection_id = projection(h, "app:item_fold") }
                local exposed, err = caller("contract_request", { contract = "kickside.work:board", method = "plugin_feed", value = feed_request })
                test.is_nil(exposed)
                test.eq(assert(err):details().code, "plugin_projection_binding")
            end
            local public = assert(reader("list_changes", {}))
            test.eq(#public.items, 0)
            test.is_nil((json.encode(public.next):find(hidden, 1, true)))

            local visible = steps.create(h, "task")
            local next_page, err = reader("list_changes", { cursor = public.next })
            assert(next_page, steps.detail(err))
            test.eq(#next_page.items, 1)
            test.eq(next_page.items[1].item_id, visible)
            local _, raw_err = reader("events", {})
            test.eq(raw_err:kind(), errors.PERMISSION_DENIED)
        end)
        test.it("rebuilds current state when effective configuration changes", function()
            local h = fixture.board()
            steps.create(h, "task", {})
            activate(h, true)
            ready(h, false)
            local _, original = projection(h, "app:item_fold")
            test.eq(rows(h)[1].marker, "initial")
            settle_lifecycle(h, function()
                assert(h.call("configure_plugin", { plugin = PLUGIN, config = { marker = "reconfigured" } }))
            end, function()
                local _, body = projection(h, "app:item_fold")
                return body.worker_config.config.marker == "reconfigured"
            end)
            covered(h, PLUGIN, "app:item_fold")
            test.eq(rows(h)[1].marker, "reconfigured")
            local _, stale = h.call("projection_feed_probe", { plugin = PLUGIN, kind = "app:item_fold", token = original.token })
            test.eq(stale:kind(), errors.INVALID)
            test.eq(#rows(h), 1)
            test.eq(tonumber(rows(h)[1].deliveries), 2)
        end)
        test.it("keeps cursor and folded rows for unchanged config and unrelated schema changes", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            steps.create(h, "task", {})
            activate(h, true)
            local before = ready(h, false)
            local recorded = rows(h)
            local applied = assert(h.call("apply_schema", { declaration = { fields = { { code = "note", form = "text" } } } }))
            local configured = assert(h.call("configure_plugin", { plugin = PLUGIN, config = {} }))
            test.is_true(configured.seq > applied.seq)
            assert(h.call("plugin_sync", {}))
            covered(h, PLUGIN, "app:item_fold", configured.seq)
            local after = view(h).projections["app:item_fold"]
            test.is_true(after.last_seq >= before.last_seq)
            assert(h.call("plugin_sync", {}))
            test.eq(view(h).projections["app:item_fold"].last_seq, after.last_seq)
            local held = rows(h)
            test.eq(#held, #recorded)
            for i, row in ipairs(held) do for k, v in pairs(recorded[i]) do test.eq(row[k], v) end end
        end)
        test.it("parks only the failing plugin cursor while board commands and reads continue", function()
            local h = fixture.board()
            activate(h, true, { fail = true })
            local first = steps.create(h, "task", {})
            local state = ready(h, true)
            test.not_nil(state.error)
            local second = steps.create(h, "task", {})
            test.eq(assert(steps.get(h, first)).item.id, first)
            test.eq(assert(steps.get(h, second)).item.id, second)
            test.is_true(view(h).projections["app:item_fold"].parked)
            test.eq(view(h).projections["app:item_fold"].last_seq, state.last_seq)
        end)
        test.it("matches a holder's restricted edit in a caught-up plugin scope", function()
            local owner, holder = scoped.admin(), scoped.member()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[7] = { code = "level", form = "text", index = "key" }
            declaration.item_types[3].fields[4] = "level"
            declaration.visibility = { field = "level", levels = {
                { id = "private", holders = { { user = holder.id } } },
            } }
            declaration.plugins = { { use = PLUGIN } }
            declaration.scopes = { "app:fold_scope", "app:fold_search" }
            local h = scoped.board(owner, declaration)
            assert(h.call("grant", { subject_id = holder.id, mask = 3 }))
            local public = steps.create(h, "task", { title = "Public anchor" })
            local created = assert(holder.call("apply", { ops = { { op = "create", type = "task",
                values = { title = "Restricted estimate", level = "private", estimate = 100 } } } }, h.id)).outcomes[1]
            test.eq(created.status, "applied")
            local item = created.item
            local hidden, hidden_err = h.call("get", { item = { id = item } })
            test.is_nil(hidden)
            test.eq(hidden_err:kind(), errors.NOT_FOUND)
            ready(h, false)
            local scopes = { { id = "app:fold_scope", where = { marker = { eq = "over_estimate" } } } }
            test.eq(#assert(holder.call("query", { scopes = scopes }, h.id)).items, 0)

            local edited = assert(holder.call("apply", { ops = { { op = "set", item = item, values = { estimate = 50 } } } }, h.id)).outcomes[1]
            test.eq(edited.status, "applied")
            local visible = assert(holder.call("get", { item = { id = item } }, h.id))
            test.eq(visible.item.values.estimate, 50)
            steps.one(h, { op = "comment", item = public, body = "Advance the state feed" })
            covered(h, PLUGIN, "app:item_fold", visible.as_of)

            local request = { scopes = scopes, min_seq = visible.as_of }
            local matches = assert(holder.call("query", request, h.id)).items
            test.eq(#matches, 1)
            test.eq(matches[1].id, item)
            test.eq(assert(holder.call("count", request, h.id)).total, 1)
            test.eq(#assert(h.call("query", request)).items, 0)
            test.eq(assert(h.call("count", request)).total, 0)
            test.eq(#assert(h.call("query", { where = { match = item }, min_seq = visible.as_of })).items, 0)
        end)

        test.it("returns verified scope results at the budget and refuses a complete selection", function()
            local h = fixture.board()
            activate(h, true)
            local item = steps.create(h, "task", { title = "Verified scope item" })
            local later = steps.create(h, "task", { title = "Later scope item" })
            ready(h, false)
            covered(h, PLUGIN, "app:item_fold", assert(steps.get(h, later)).as_of)
            local scopes = { { id = "app:fold_scope", where = { marker = { eq = "verification_budget" } } } }
            local second_match = item > later and item or later
            local page = assert(h.call("query", {
                scopes = scopes, group_by = "state", where = { field = "id", op = "eq", value = second_match },
            }))
            test.is_true(page.incomplete)
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, second_match)
            local count = assert(h.call("count", { scopes = scopes }))
            test.is_true(count.incomplete)
            test.eq(count.total, 2)
            local selection, err = h.call("query", { scopes = scopes, require_complete = true })
            test.is_nil(selection)
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.eq(err:details().code, "selection_incomplete")
            for name in pairs(err:details()) do test.eq(name, "code") end
        end)

        test.it("fences plugin scope reads until the backing projection catches up", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            assert(h.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } }, scopes = { "app:fold_scope", "app:fold_search" } } }))
            local item = steps.create(h, "task", { title = "Before" })
            ready(h, false)
            assert(h.call("configure_plugin", { plugin = PLUGIN, config = { fail = true } }))
            ready(h, true)
            local edit = assert(steps.apply(h, { { op = "set", item = item, values = { title = "After" } } }))
            test.eq(edit.outcomes[1].status, "applied")
            local seq = assert(member.call("get", { item = { id = item } }, h.id)).as_of
            test.is_true(view(h).projections["app:item_fold"].last_seq < seq)
            local scope = { id = "app:fold_scope", where = { seq = { eq = seq } } }
            test.eq(#assert(member.call("query", { scopes = { scope } }, h.id)).items, 0)
            test.eq(#assert(member.call("query", { min_seq = seq }, h.id)).items, 1)
            for _, read in ipairs({
                { method = "query", request = { scopes = { scope }, min_seq = seq } },
                { method = "count", request = { scopes = { scope }, min_seq = seq } },
                { method = "query", request = { where = { match = item }, min_seq = seq } },
            }) do
                local page, err = member.call(read.method, read.request, h.id)
                test.is_nil(page)
                test.not_nil(err)
                test.eq(err:kind(), errors.UNAVAILABLE)
                test.is_true(err:retryable())
                test.eq(err:details().code, "projection_pending")
                test.eq(err:details().min_seq, seq)
                test.eq(err:details().applied_seq, view(h).projections["app:item_fold"].last_seq)
            end
            assert(h.call("configure_plugin", { plugin = PLUGIN, config = {} }))
            ready(h, false)
            covered(h, PLUGIN, "app:item_fold", seq)
            local page = assert(member.call("query", { scopes = { scope }, min_seq = seq }, h.id))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, item)
            test.eq(page.items[1].values.title, "After")
            test.eq(assert(member.call("count", { scopes = { scope }, min_seq = seq }, h.id)).total, 1)
            local matched = assert(member.call("query", { where = { match = item }, min_seq = seq }, h.id))
            test.eq(#matched.items, 1)
            test.eq(matched.items[1].id, item)
        end)
        test.it("records Threads registration failures for missing and wrong-kind workers", function()
            for id, kind in pairs({ ["app:missing_worker_plugin"] = errors.NOT_FOUND, ["app:wrong_worker_plugin"] = errors.INVALID }) do
                local h = fixture.board()
                settle_lifecycle(h, function()
                    steps.call(h, "apply_schema", { declaration = { plugins = { { use = id } } } })
                end)
                local failed = plugin_view(h, id, "schema_options").lifecycle
                test.eq(failed.state, "failed")
                test.eq(failed.error.kind, kind)
            end
        end)
        test.it("isolates a declaration that becomes malformed from host progress and other plugins", function()
            local h = fixture.board({ policy = "app:plugin_job_fixture_calls" })
            activate(h, true)
            ready(h, false)
            revise(PLUGIN, function(described) described.capabilities.projections[1].input = "invalid" end)
            local item = steps.create(h, "task", { title = "host continues" })
            local _, sync_err = h.call("plugin_sync", {})
            test.is_nil(sync_err)
            test.eq(assert(steps.get(h, item)).item.values.title, "host continues")
            test.eq(#attachments(h), 1)
        end)
        test.it("rebuilds an unchanged configuration at a new declared revision", function()
            local h = fixture.board()
            steps.create(h, "task", {})
            activate(h, true)
            ready(h, false)
            revise(PLUGIN, function(meta) meta.capabilities.projections[1].revision = 2 end)
            updated_projection(h, "app:item_fold", 2, function() steps.call(h, "update", {}) end)
            local folded = rows(h)
            test.eq(#folded, 1)
            test.eq(tonumber(folded[1].deliveries), 2)
            local events = assert(h.call("events", {})).events
            local rebuilt = 0
            for _, event in ipairs(events) do if event.type == "kickside.work.events:plugin.rebuild" then rebuilt = rebuilt + 1 end end
            test.eq(rebuilt, 1)
        end)
        test.it("refuses lifecycle provisioning by a board reader", function()
            local h = fixture.board()
            local reader, id = fixture.user(h)
            assert(h.call("grant", { subject_id = id, mask = 1 }))
            local _, err = reader("plugin_sync", {})
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end
return { run = test.run_cases(define) }
