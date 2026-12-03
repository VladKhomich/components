-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local contract = require("contract")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local agent_cases = require("agent_cases")
local registry = require("registry")
local sql = require("sql")
local time = require("time")
local channel = require("channel")
local faults = require("faults")
local fs = require("fs")
local funcs = require("funcs")
local jobs = require("jobs")
local job_wait = require("job_wait")
local uuid = require("uuid")

type Map = { [string]: unknown }
local PLUGIN = "app.compliance:plugin"
local CERT = "app.compliance:certificate"
local VALIDATOR = "app.compliance:validate"
local CHECK = "app.compliance:check"
local SCOPE = "app.compliance:approved"
local REPLICA = "app.compliance:replica"
local EVENTS = "app.compliance:events"
local PEER = "app:folding_plugin"
local KEY = "kickside.pim.plugin:" .. PLUGIN
local TOOL = "app.compliance:approved_items"
local UI = "app.compliance:catalog_ui"
local PACK = "app.compliance:pack"
local LINK = "compliance.supplier"

local function execute(statement: string, params: { unknown }?)
    local db = assert(sql.get("app:db"))
    local _, err = db:execute(statement, params or {})
    db:release()
    assert(not err, tostring(err))
end

local function prepare_tables()
    execute([[CREATE TABLE IF NOT EXISTS pim_test_compliance_replica (
        catalog_id TEXT NOT NULL, product_id TEXT NOT NULL, attachment_id TEXT NOT NULL, region TEXT NOT NULL,
        PRIMARY KEY (catalog_id, product_id))]])
    execute([[CREATE INDEX IF NOT EXISTS pim_test_compliance_replica_attachment
        ON pim_test_compliance_replica (attachment_id, product_id)]])
    execute([[CREATE TABLE IF NOT EXISTS pim_test_compliance_events (
        catalog_id TEXT NOT NULL, seq BIGINT NOT NULL, attachment_id TEXT NOT NULL, event_type TEXT NOT NULL,
        PRIMARY KEY (catalog_id, seq))]])
    execute([[CREATE INDEX IF NOT EXISTS pim_test_compliance_events_attachment
        ON pim_test_compliance_events (attachment_id, seq)]])
end

local function count(catalog_id: string, events: boolean?): integer
    local statement = events and "SELECT COUNT(*) AS n FROM pim_test_compliance_events WHERE catalog_id=$1"
        or "SELECT COUNT(*) AS n FROM pim_test_compliance_replica WHERE catalog_id=$1"
    local db = assert(sql.get("app:db"))
    local rows, err = db:query(statement, { catalog_id })
    db:release()
    assert(not err, tostring(err))
    return math.tointeger(assert(rows)[1].n) :: integer
end

local function plugin_job(catalog_id: string): Map
    local found = assert(jobs.list_owner_jobs({ kind = "component", id = catalog_id },
        { job_type = "kickside.pim.jobs:plugins" }, 1))
    return assert(found[1]) :: Map
end

local function call(h: fixture.Handle, op: string, request: Map?): Map
    local out, err = h.call(op, request or {})
    assert(not err and out, tostring(err or op))
    return out :: Map
end

local function plugin(h: fixture.Handle): Map
    for _, entry in ipairs(call(h, "get_schema").plugins) do
        if entry.plugin == PLUGIN then return entry end
    end
    error("supplier compliance absent from catalog schema")
end

local function activate(h: fixture.Handle, mode: string?, enforced: boolean?, peer: boolean?): Map
    local members = { { use = PLUGIN } }
    if peer then members[#members + 1] = { use = PEER } end
    return call(h, "apply_schema", { declaration = {
        plugins = members,
        aspects = { { namespace = "base", attributes = {
            { code = "label", type = "kickside.pim.types:text", index = "text" },
            { code = "reviewer", type = "kickside.pim.types:identifier", index = "key" },
            { code = "reviewed_at", type = "kickside.pim.types:datetime", index = "key" },
        } } },
        families = { { code = "supplier_item", aspects = { "base", "compliance" },
            requirements = { { id = "web", require = { "base.label" } } },
            checks = { { check = CHECK, reads = { "compliance.certificate" }, config = { mode = mode }, enforce = enforced and "write" or nil } } } },
        scopes = { SCOPE },
        sources = { { id = "supplier_compliance", writes = { "compliance" } } },
        channels = { { id = "web", requirements = { "web" } } },
    } })
end

local function item(sku: string, value: string?): Map
    local sets = { { attr = "base.label", value = "Outdoor boots" } }
    if value then sets[#sets + 1] = { attr = "compliance.certificate", value = value } end
    return { product = { sku = sku }, create = { family = "supplier_item" }, set = sets }
end

local function put(h: fixture.Handle, sku: string, value: string?): Map
    return call(h, "apply", { items = { item(sku, value) } }).outcomes[1]
end

local function idle_plugin_job(catalog_id: string): Map
    local job = job_wait.settled(plugin_job(catalog_id).id, 5, true)
    test.eq(job.status, "pending")
    test.is_true(tonumber(job.execution_seq) > 0)
    return job
end

local function await_cleanup_failure(h: fixture.Handle, message: string)
    local deadline = time.now():add(5 * time.SECOND)
    local failure
    repeat
        failure = plugin_job(h.id).last_error
        if failure then break end
        time.after("50ms"):receive()
    until not time.now():before(deadline)
    test.not_nil(assert(failure):find(message, 1, true), failure)
    local state = plugin(h)
    test.is_false(state.active)
    test.eq(state.lifecycle.state, "pending")
    test.eq(state.lifecycle.error.code, "plugin_cleanup_unavailable")
    test.eq(count(h.id), 1)
end

local function ready(h: fixture.Handle, kind: string): Map
    fixture.await_plugin_job(h, 5)
    local state = plugin(h)
    test.eq(state.lifecycle.state, "ready", tostring(state.lifecycle.error and state.lifecycle.error.message))
    return assert(state.projections[kind], "projection was not registered: " .. kind)
end

local function settle(h: fixture.Handle, kind: string)
    ready(h, kind)
    local result = call(h, "settle", { kind = kind, projection_key = KEY, max_ticks = 40 })
    test.is_true(result.done)
end

local function changed(id: string, meta: Map?, data: Map?, run: () -> ())
    local original = assert(registry.get(id))
    local changes = assert(registry.snapshot()):changes()
    if meta or data then
        changes:update({ id = id, kind = original.kind, meta = meta or original.meta, data = data or original.data })
    else
        changes:delete(id)
    end
    assert(not select(2, changes:apply()))
    local ok, err = pcall(run)
    local restore = assert(registry.snapshot()):changes()
    local entry = { id = id, kind = original.kind, meta = original.meta, data = original.data }
    if meta or data then restore:update(entry) else restore:create(entry) end
    assert(not select(2, restore:apply()))
    assert(ok, tostring(err))
end

local function copy(value: Map): Map
    local out: Map = {}
    for key, member in pairs(value) do out[key] = member end
    return out
end

local function version(revision: integer, interface_version: integer?): Map
    local installed = assert(assert(contract.get("kickside.pim:plugin")):open(PLUGIN))
    local description = assert(installed:describe({}))
    description.projections[2].revision = revision
    description.interface_version = interface_version or 1
    return description
end

local function description_source(description: Map): string
    return 'return { describe = function() return require("json").decode(' ..
        string.format("%q", assert(json.encode(description))) .. ') end }'
end

local function changed_description(description: Map, run: () -> ())
    local id = "app.compliance:describe"
    local data = copy(assert(registry.get(id)).data)
    data.source = description_source(description)
    data.modules = { "json" }
    changed(id, nil, data, run)
end

local function define()
    test.describe("third-party supplier compliance", function()
        test.it("lists the app and pack from describe and resolves the pack on create", function()
            local h = fixture.catalog({ bare = true })
            local options = call(h, "schema_options")
            local apps, packs = {}, {}
            for _, app in ipairs(options.ui_apps or {}) do apps[app.id] = app end
            for _, pack in ipairs(options.packs or {}) do packs[pack.id] = pack end
            local created, err = h.executor:call("app:pim_call", { op = "create", request = {
                idempotency_key = "described-pack", title = "Described pack", pack = PACK,
            } })
            assert(created, tostring(err))
            test.eq(assert(apps[UI]).component, "pim-test-compliance")
            test.eq(assert(packs[PACK]).ui_app, UI)
            local listed = assert(h.executor:call("app:pim_call", { op = "list", request = { ui_app = UI } }))
            test.eq(listed.catalogs[1].catalog_id, created.catalog_id)
        end)

        test.it("publishes placements only while the active plugin is admitted", function()
            prepare_tables()
            local h = scoped.catalog(scoped.member(), true)
            test.eq(#(plugin(h).placements or {}), 0)
            activate(h)
            local placements = plugin(h).placements or {}
            test.eq(#placements, 5)
            test.eq(placements[1].slot, "panel")
            test.eq(placements[1].tag, "pim-test-compliance")
            changed("app.compliance:pim_plugin", nil, nil, function()
                local view = plugin(h)
                test.is_true(view.active)
                test.is_false(view.installed)
                test.eq(#(view.placements or {}), 0)
            end)
        end)

        test.it("refuses an update to an app when the provider is not admitted", function()
            local h = scoped.catalog(scoped.member(), true)
            changed("app.compliance:pim_plugin", nil, nil, function()
                local result, err = h.call("update", { ui_app = UI })
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.INVALID)
                test.eq(err:details().code, "invalid_ui_app")
                local options = call(h, "schema_options")
                for _, app in ipairs(options.ui_apps) do test.is_true(app.id ~= UI) end
                for _, pack in ipairs(options.packs) do test.is_true(pack.id ~= PACK) end
                for _, link in ipairs(options.link_kinds) do test.is_true(link.kind ~= LINK) end
            end)
        end)

        test.it("publishes registered placement tags and serves a typed, indexed field through its scope and tool", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true, tools = true })
            local inactive = fixture.catalog({ bare = true, tools = true })
            local option = plugin(h)
            test.is_true(option.installed)
            test.is_false(option.active)
            test.eq(option.interface_version, 1)
            activate(h)
            local bundle = assert(assert(fs.get("app.compliance:files")):readfile("panel.js"))
            for _, placement in ipairs(plugin(h).placements) do
                local tag = placement.tag
                local view = assert(registry.find({ ["meta.type"] = "view.component", ["meta.tag_name"] = tag }))
                test.eq(#view, 1)
                test.eq(view[1].meta.entry_point, "panel.js")
                test.not_nil(bundle:find(tag, 1, true))
            end
            test.eq(plugin(h).config.region, "EU")
            local schema = call(h, "get_schema")
            test.eq(schema.attributes["compliance.certificate"].type, CERT)
            test.eq(schema.attributes["compliance.certificate"].plugin, PLUGIN)
            test.eq(schema.declaration.plugins[1].schema.version, "EU")
            test.eq(put(h, "BOOT", "eu-123").outcome, "created")
            test.eq(put(h, "BAD", "invalid").outcome, "invalid")
            local boot = call(h, "get", { product = { sku = "BOOT" } })
            test.eq(boot.values["compliance.certificate"].value, "EU-123")
            local delivered = call(h, "sink", { sink_op = "upsert", origin = "supplier:import",
                idempotency_key = "supplier-link", config = { source = "supplier_compliance" },
                input = { sku = "BOOT", set = {
                    { attr = "compliance.supplier", value = { ref = { "compliance.supplier", "northwind" } } },
                } },
            })
            test.is_true(delivered.success)
            test.eq(delivered.result, "updated")
            local review = call(h, "apply", { items = { { product = { sku = "BOOT" }, expect_version = "any", set = {
                { attr = "base.reviewer", value = h.actor:id() },
                { attr = "base.reviewed_at", value = "2025-04-22T12:30:00Z" },
            } } } }).outcomes[1]
            test.eq(review.outcome, "updated")
            local reviewed = call(h, "query", { where = { ["and"] = {
                { field = "base.reviewer", op = "eq", value = { ["$actor"] = "id" } },
                { field = "base.reviewed_at", op = "lt", value = { ["$now"] = "PT0S" } },
            } } })
            test.eq(reviewed.items[1].sku, "BOOT")
            local _, bad_operand = h.call("query", { where = { field = "base.reviewer", op = "eq", value = { ["$supplier"] = "id" } } })
            test.eq(bad_operand:kind(), errors.INVALID)
            local released = call(h, "release", { items = { { product = { sku = "BOOT" }, expect_version = review.version } } }).outcomes[1]
            test.eq(released.outcome, "released", require("json").encode(released))
            local snapshot = call(h, "get_release", { release_id = released.release_id }).release.snapshot
            test.eq(snapshot.links["compliance.supplier:northwind"].label, "Northwind Supplies")
            local links = call(h, "list_links", { kind = "compliance.supplier", target = "northwind" })
            test.eq(#links.items, 1)
            local hits = call(h, "query", { where = { field = "compliance.certificate", op = "eq", value = "EU-123" } })
            test.eq(hits.items[1].sku, "BOOT")
            settle(h, REPLICA)
            settle(h, EVENTS)
            test.is_true(count(h.id, true) > 0)
            local scoped = call(h, "query", { text = "boots", scopes = { { id = SCOPE, where = { region = { eq = "EU" } } } } })
            test.eq(scoped.items[1].sku, "BOOT")
            agent_cases.check(h, inactive, PLUGIN, { TOOL }, {})
            test.eq(assert(h.executor:call(TOOL, { catalog_id = h.id, region = "EU" })).items[1].sku, "BOOT")
            local _, denied = inactive.executor:call(TOOL, { catalog_id = inactive.id, region = "EU" })
            test.eq(denied:details().code, "plugin_inactive")
        end)

        test.it("publishes approvals on the attachment thread while the catalog feed stays independent", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            local product = put(h, "APPROVED", "EU-207")
            settle(h, REPLICA)
            local port = assert(registry.get("app.compliance:approval_port"))
            test.eq(port.data.binding, "app.compliance:attachment")
            local attachment = call(h, "plugin_context", { plugin = PLUGIN }).attachment_id
            local event_type = port.data.event
            local request = { catalog_id = h.id, sku = "APPROVED" }
            assert(h.executor:call("app.compliance:approve", request))
            assert(h.executor:call("app.compliance:approve", request))
            test.is_true(call(h, "settle").done)
            local approvals = 0
            for _, event in ipairs(call(h, "events").events) do test.is_false(event.type == event_type) end
            local own = assert(h.executor:call("app:pim_call", { op = "events", catalog_id = attachment }))
            for _, event in ipairs(own.events) do
                if event.type == event_type then
                    local body = type(event.body) == "string" and assert(require("json").decode(event.body)) or event.body
                    test.eq(body.product_id, product.product_id)
                    approvals = approvals + 1
                end
            end
            test.eq(approvals, 1)
            local page = call(h, "plugin_feed", { plugin = PLUGIN, kind = REPLICA })
            test.eq(#page.changes, 1)
            test.is_true(page.done)
        end)

        test.it("rejects a write-enforced broken check before committing the item", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h, "scalar", true)
            local before = call(h, "get_schema").as_of
            local outcome = put(h, "REJECTED", "EU-123")
            test.eq(outcome.outcome, "invalid")
            test.eq(outcome.findings[1].code, "check_unavailable")
            test.eq(call(h, "get_schema").as_of, before)
        end)

        test.it("keeps accepted values when a newer validator rejects them", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            test.eq(put(h, "OLD", "EU-123").outcome, "created")
            local data = copy(assert(registry.get(VALIDATOR)).data)
            data.source = [[return { validate = function(input)
                local results = {}
                for i = 1, #input.values do
                    results[i] = { findings = { { code = "certificate_expired", message = "Certificate format retired" } } }
                end
                return { results = results }
            end }]]
            changed(VALIDATOR, nil, data, function()
                test.eq(put(h, "NEW", "EU-456").outcome, "invalid")
                local found = call(h, "get", { product = { sku = "OLD" } })
                test.eq(found.values["compliance.certificate"].value, "EU-123")
                test.eq(call(h, "apply", { items = { { product = { sku = "OLD" }, expect_version = "any",
                    set = { { attr = "base.label", value = "Updated boots" } } } } }).outcomes[1].outcome, "updated")
            end)
        end)

        test.it("parks a crashed state worker with no partial page and recovers through a fresh registration while a peer advances", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h, nil, nil, true)
            test.eq(put(h, "ORIGINAL", "EU-100").outcome, "created")
            settle(h, REPLICA)
            test.eq(count(h.id), 1)
            call(h, "configure_plugin", { plugin = PLUGIN, config = { region = "EU", crash = true } })
            test.eq(put(h, "SECOND", "EU-101").outcome, "created")
            ready(h, REPLICA)
            local _, refused = h.call("settle", { kind = REPLICA, projection_key = KEY })
            test.eq(assert(refused):kind(), errors.CONFLICT)
            local parked = assert(plugin(h).projections[REPLICA])
            test.is_true(parked.parked)
            test.not_nil(parked.error)
            test.eq(count(h.id), 1)
            settle(h, EVENTS)
            local peer = call(h, "settle", { kind = "app:product_fold", projection_key = "kickside.pim.plugin:" .. PEER })
            test.is_true(peer.done)
            test.eq(#call(h, "query").items, 2)
            call(h, "configure_plugin", { plugin = PLUGIN, config = { region = "EU", crash = false } })
            settle(h, REPLICA)
            test.eq(count(h.id), 2)
        end)

        test.it("resets on both a projection revision upgrade and downgrade and refuses a future interface", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            put(h, "VERSIONED", "EU-321")
            settle(h, REPLICA)
            local first = ready(h, REPLICA).last_seq
            changed_description(version(2), function()
                call(h, "apply", { items = { item("AFTER-UPGRADE", "EU-322") } })
                settle(h, REPLICA)
                test.is_true(ready(h, REPLICA).last_seq > first)
                test.eq(count(h.id), 2)
            end)
            call(h, "apply", { items = { item("AFTER-DOWNGRADE", "EU-323") } })
            settle(h, REPLICA)
            local downgraded = ready(h, REPLICA)
            test.is_true(downgraded.last_seq > first + 1)
            test.is_false(downgraded.parked)
            changed_description(version(1, 2), function()
                local state = plugin(h)
                test.is_true(state.active)
                test.eq(state.problem.code, "plugin_interface_version_unsupported")
                test.eq(state.lifecycle.state, "failed")
                local _, refused = h.call("plugin_context", { plugin = PLUGIN })
                test.eq(refused:details().code, "plugin_interface_version_unsupported")
                test.eq(#call(h, "query").items, 3)
            end)
        end)

        test.it("reports a stale description without changing catalog or job rows", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            local before = idle_plugin_job(h.id)
            changed_description(version(2), function()
                test.eq(plugin(h).lifecycle.state, "stale")
                local context = call(h, "plugin_context", { plugin = PLUGIN })
                test.eq(context.lifecycle.state, "stale")
                test.is_nil(context.projections[REPLICA], "progress from the old revision stays hidden")
                for _, option in ipairs(call(h, "schema_options").plugins) do
                    if option.plugin == PLUGIN then test.eq(option.lifecycle.state, "stale") end
                end
                local after = plugin_job(h.id)
                test.eq(after.plugin_state, before.plugin_state)
                test.eq(after.wake_generation, before.wake_generation)
                test.eq(after.execution_seq, before.execution_seq)
                test.eq(after.scheduled_at, before.scheduled_at)
            end)
        end)

        test.it("leaves a converged plugin slot idle without a scheduled run", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            test.is_nil(idle_plugin_job(h.id).scheduled_at)
        end)

        test.it("advances stale catalogs only during the reconciliation job", function()
            prepare_tables()
            local stale, current = fixture.catalog({ bare = true }), fixture.catalog({ bare = true })
            activate(stale)
            local first = ready(stale, REPLICA).last_seq
            call(current, "apply_schema", { declaration = { plugins = { { use = PEER } } } })
            local before = idle_plugin_job(current.id)
            changed_description(version(2), function()
                test.eq(plugin(stale).lifecycle.state, "stale")
                local head = assert(math.tointeger(call(stale, "get_catalog").last_event_seq))
                local rebuilt = fixture.watch_thread(stale, "plugin:" .. PLUGIN, head)
                local sweep = uuid.v4()
                local job = assert(jobs.enqueue({ namespace = "pim", scope = "plugins_reconcile", key = sweep,
                    owner_locator = { kind = "installation", id = "kickside.pim" },
                    job_type = "kickside.pim.jobs:plugins_reconcile", immutable_payload = { sweep = sweep, after = "" } }))
                test.eq(job_wait.settled(job.id, 5).status, "done")
                test.is_true(rebuilt() > first)
                settle(stale, REPLICA)
                test.is_true(ready(stale, REPLICA).last_seq > first)
                test.eq(idle_plugin_job(current.id).wake_generation, before.wake_generation)
            end)
        end)

        test.it("restamps existing products after a check revision changes", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            local original = put(h, "CHECK-BEFORE", "EU-324")
            settle(h, REPLICA)
            local before = call(h, "get_schema").as_of
            local description = version(1)
            description.checks[1].revision = description.checks[1].revision + 1
            changed_description(description, function()
                put(h, "CHECK-AFTER", "EU-325")
                fixture.await_plugin_job(h, 5)
                steps.checked(h)
                local stamp
                for _, event in ipairs(fixture.events(h)) do
                    if event.type == "kickside.pim.events:product.checked" and event.seq > before
                        and event.body.product_id == original.product_id then stamp = event end
                end
                test.not_nil(stamp, "the existing product did not receive a new check stamp")
            end)
        end)

        test.it("converges when the last described check is removed", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            local description = version(1)
            description.checks = nil
            changed_description(description, function()
                put(h, "CHECK-REMOVED", "EU-326")
                settle(h, REPLICA)
                test.eq(plugin(h).lifecycle.state, "ready")
                local kind = "kickside.pim.events:plugin.rebuild"
                local schema = assert(registry.get(kind)).data.schema
                local rebuilt
                for _, event in ipairs(fixture.events(h)) do
                    if event.type == kind and event.body.checks_only then rebuilt = event.body end
                end
                local body = assert(rebuilt)
                local valid, err = json.validate(schema, body)
                test.is_true(valid, tostring(err))
                test.eq(assert(json.encode(body.check_revisions)), "{}")
            end)
        end)

        test.it("preserves the current event cursor when its sibling registration is missing", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            put(h, "PARTIAL", "EU-401")
            settle(h, EVENTS)
            settle(h, REPLICA)
            local before = ready(h, EVENTS).last_seq
            call(h, "remove_plugin_projection", { kind = REPLICA, projection_key = KEY })
            local view = plugin(h)
            test.eq(view.projections[EVENTS].last_seq, before)
            test.is_nil(view.projections[REPLICA])
        end)

        test.it("refuses scope and link conflicts when used and keeps unrelated schemas writable", function()
            local first = fixture.catalog({ bare = true })
            local second = fixture.catalog({ bare = true })
            local competing = "app.compliance:competing"
            local describe = "app.compliance:competing_describe"
            local manifest = "app.compliance:competing_manifest"
            local policy = "app.compliance:competing_admission"
            local changes = assert(registry.snapshot()):changes()
            changes:create({ id = describe, kind = "function.lua", meta = {},
                data = { source = description_source({ interface_version = 1, title = "Competing",
                    attachment = "app.compliance:attachment", manifest = manifest,
                    link_kinds = { { kind = LINK, title = "Competing", binding = "app.compliance:competing_link" } },
                    scopes = { { id = SCOPE, title = "Competing", access = "read", filters = {} } } }), method = "describe", modules = { "json" } } })
            changes:create({ id = competing, kind = "contract.binding", meta = {},
                data = { contracts = { { contract = "kickside.pim:plugin", methods = { describe = describe,
                    validate_config = "app.compliance:plugin_ok", attached = "app.compliance:plugin_ok", detached = "app.compliance:plugin_ok" } } } } })
            changes:create({ id = manifest, kind = "registry.entry",
                meta = { type = "kickside.pim.plugin", attachment = "app.compliance:attachment", binding = competing } })
            changes:create({ id = policy, kind = "security.policy", meta = { private = true },
                data = { groups = { "kickside.pim.security:plugins" },
                    policy = { resources = { competing }, actions = { "contract.open" }, effect = "allow" } } })
            assert(not select(2, changes:apply()))
            local ok, err = pcall(function()
                local _, collision = first.call("apply_schema", { declaration = {
                    plugins = { { use = PLUGIN }, { use = competing } }, scopes = { SCOPE },
                } })
                test.not_nil(collision)
                test.eq(collision:details().code, "plugin_seam_conflict")
                local _, link_collision = first.call("plan_schema", { declaration = { aspects = {
                    { namespace = "links", attributes = {
                        { code = "supplier", type = "kickside.pim.types:link", config = { target = LINK } },
                    } },
                } } })
                test.eq(assert(link_collision):details().code, "plugin_seam_conflict")
                test.eq(link_collision:details().seam, LINK)
                call(second, "apply_schema", { declaration = { aspects = {
                    { namespace = "independent", attributes = { { code = "title", type = "kickside.pim.types:text" } } },
                } } })
            end)
            local restore = assert(registry.snapshot()):changes()
            restore:delete(policy)
            restore:delete(manifest)
            restore:delete(competing)
            restore:delete(describe)
            assert(not select(2, restore:apply()))
            assert(ok, tostring(err))
        end)

        test.it("applies unrelated catalog schema while an inactive plugin has an unreadable worker", function()
            local h = scoped.catalog(scoped.member())
            local description = version(1)
            description.projections[2].worker = "app.compliance:unavailable_worker"
            changed_description(description, function()
                local result = call(h, "apply_schema", { declaration = { aspects = { {
                    namespace = "independent",
                    attributes = { { code = "title", type = "kickside.pim.types:text" } },
                } } } })
                test.eq(result.class, "additive")
            end)
        end)

        test.it("paces state backfill over multiple pages and isolates a lagging catalog", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            call(h, "pause_plugin_projection", { kind = REPLICA, projection_key = KEY })
            local paused = ready(h, REPLICA)
            test.is_true(paused.parked)
            test.eq(paused.status, "paused")
            local last = paused.last_seq
            local items = {}
            for i = 1, 240 do items[i] = item(string.format("BULK-%03d", i), "EU-123") end
            local first = call(h, "apply", { items = items })
            test.is_true(first.applied)
            test.eq(#first.outcomes, 240)
            test.eq(ready(h, REPLICA).last_seq, last)
            test.eq(count(h.id), 0)
            local page = call(h, "plugin_feed", { plugin = PLUGIN, kind = REPLICA })
            test.eq(#page.changes, 200)
            test.is_false(page.done)
            local remainder = call(h, "plugin_feed", { plugin = PLUGIN, kind = REPLICA, token = page.token })
            test.eq(#remainder.changes, 40)
            test.is_true(remainder.done)
            local other = fixture.catalog({ bare = true })
            activate(other)
            put(other, "OTHER", "EU-505")
            settle(other, REPLICA)
            test.eq(count(other.id), 1)
            call(h, "resume_plugin_projection", { kind = REPLICA, projection_key = KEY })
            settle(h, REPLICA)
            test.eq(count(h.id), 240)
            local out = call(h, "query", { scopes = { { id = SCOPE, where = { region = { eq = "EU" } } } }, limit = 12 })
            test.eq(#out.items, 12)
            test.not_nil(out.after)
        end)

        test.it("keeps another nineteen projections unchanged when one catalog receives an event", function()
            prepare_tables()
            local catalogs = {}
            local positions = {}
            for i = 1, 20 do
                local h = fixture.catalog({ bare = true })
                activate(h)
                settle(h, REPLICA)
                positions[i] = ready(h, REPLICA).last_seq
                catalogs[i] = h
            end
            local target = catalogs[20]
            put(target, "ISOLATED", "EU-505")
            settle(target, REPLICA)
            test.is_true(ready(target, REPLICA).last_seq > positions[20])
            test.eq(count(target.id), 1)
            for i = 1, 19 do
                local h = catalogs[i]
                test.eq(ready(h, REPLICA).last_seq, positions[i])
                test.eq(count(h.id), 0)
            end
        end)

        test.it("orders two plugin fields consistently and refuses a competing field namespace", function()
            prepare_tables()
            local first = fixture.catalog({ bare = true })
            local second = fixture.catalog({ bare = true })
            local shelf = { use = "app:shelf_plugin" }
            local own = { use = PLUGIN }
            call(first, "apply_schema", { declaration = { plugins = { shelf, own } } })
            call(second, "apply_schema", { declaration = { plugins = { own, shelf } } })
            local a, b = call(first, "get_schema").attributes, call(second, "get_schema").attributes
            test.eq(a["compliance.certificate"].id, b["compliance.certificate"].id)
            test.eq(a["shelf.bin"].id, b["shelf.bin"].id)
            local _, collision = second.call("apply_schema", { declaration = { aspects = { {
                namespace = "compliance",
                attributes = { { code = "certificate", type = "kickside.pim.types:identifier" } },
            } } } })
            test.eq(collision:kind(), errors.INVALID)
            test.not_nil(tostring(collision):find("compliance", 1, true))
        end)

        test.it("requires an explicit reset after the registration start falls below retained facts", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            local activation = activate(h)
            put(h, "RETAINED", "EU-701")
            settle(h, EVENTS)
            settle(h, REPLICA)
            call(h, "remove_plugin_projection", { kind = REPLICA, projection_key = KEY })
            local events = fixture.events(h)
            local floor = events[#events].seq
            test.is_true(floor >= activation.seq)
            faults.arm(h.id, "prune_boundary", nil, { max_pruned_seq = floor })
            call(h, "demand_plugin_job")
            fixture.await_plugin_job(h, 5)
            local failed = plugin(h).lifecycle
            test.eq(failed.state, "failed")
            test.eq(failed.error.code, "plugin_projection_history_pruned")
            test.eq(failed.error.projection, REPLICA)
            test.eq(failed.error.start_seq, activation.seq)
            test.eq(failed.error.max_pruned_seq, floor)
            test.not_nil(plugin(h).projections[EVENTS])
            test.eq(count(h.id), 1)
            local reset = call(h, "configure_plugin", { plugin = PLUGIN, config = { region = "EU" }, reset = true })
            test.is_true(reset.seq > floor)
            settle(h, REPLICA)
            test.eq(count(h.id), 1)
        end)

        test.it("reconciles a failed active plugin after the package is restored", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            changed_description(version(1, 2), function()
                local demand = call(h, "demand_plugin_job")
                local job = job_wait.settled(demand.id, 5, true)
                test.eq(job.status, "pending")
                test.is_nil(job.scheduled_at)
                test.eq(plugin(h).problem.code, "plugin_interface_version_unsupported")
            end)
            test.eq(plugin(h).lifecycle.state, "stale")
            put(h, "RESTORED-PACKAGE", "EU-704")
            settle(h, REPLICA)
            test.eq(plugin(h).lifecycle.state, "ready")
        end)

        test.it("does not run an upgraded registration against incompatible stored config", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            put(h, "CONFIGURED", "EU-703")
            settle(h, REPLICA)
            local meta = version(2)
            local config = copy(meta.config_schema)
            config.required = { "region", "issuer" }
            config.properties = copy(config.properties)
            config.properties.issuer = { type = "string" }
            meta.config_schema = config
            changed_description(meta, function()
                local before = call(h, "get_schema").as_of
                call(h, "demand_plugin_job")
                fixture.await_plugin_job(h, 5)
                local failed = plugin(h)
                test.eq(failed.lifecycle.state, "failed")
                test.eq(failed.problem.code, "plugin_config_invalid")
                test.eq(failed.problem.field, "issuer")
                test.eq(failed.lifecycle.error.field, "issuer")
                test.eq(call(h, "get_schema").as_of, before)
                local _, refused = h.call("configure_plugin", { plugin = PLUGIN, config = { region = "US" } })
                test.eq(refused:details().code, "plugin_config_invalid")
                test.eq(refused:details().field, "issuer")
                call(h, "configure_plugin", { plugin = PLUGIN, config = { region = "US", issuer = "Northwind" } })
                settle(h, REPLICA)
                test.eq(plugin(h).config.issuer, "Northwind")
            end)
        end)

        test.it("refuses a projection revision without a positive integer representation", function()
            local h = fixture.catalog({ bare = true })
            for _, invalid_revision in ipairs({ false, 0, 0.5, 1e20 }) do
                local malformed = version(1)
                malformed.projections[2].revision = invalid_revision
                changed_description(malformed, function()
                    local found = plugin(h)
                    test.eq(found.problem and found.problem.code, "plugin_projection_invalid")
                    local _, err = h.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } })
                    test.eq(err:details().code, "plugin_projection_invalid")
                end)
            end
        end)

        test.it("keeps stored data readable after uninstall and refuses to disable while adopted seams remain", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            put(h, "PERSISTENT", "EU-801")
            call(h, "update", { ui_app = UI })
            settle(h, REPLICA)
            local attachment = assert(call(h, "plugin_context", { plugin = PLUGIN }).attachment_id)
            local _, in_use = h.call("apply_schema", { declaration = { remove = { plugins = { PLUGIN } } } })
            test.not_nil(in_use)
            local query = { where = { field = "compliance.certificate", op = "eq", value = "EU-801" },
                scopes = { { id = SCOPE, where = { region = { eq = "EU" } } } } }
            test.eq(#call(h, "query", query).items, 1)
            changed(SCOPE, nil, nil, function()
                local out, err = h.call("query", query)
                test.is_nil(out)
                test.not_nil(err)
            end)
            changed(PLUGIN, nil, nil, function()
                local state = plugin(h)
                test.is_false(state.installed)
                test.is_true(state.active)
                test.eq(state.problem.code, "unknown_plugin")
                test.eq(state.references.fields[1], "compliance.certificate")
                test.eq(state.references.scopes[1], SCOPE)
                test.eq(call(h, "get", { product = { sku = "PERSISTENT" } }).values["compliance.certificate"].value, "EU-801")
                test.eq(#call(h, "query", { where = query.where }).items, 1)
                local _, stale = h.call("query", query)
                test.eq(assert(stale):details().code, "unknown_scope")
                test.eq(call(h, "get_catalog").ui_app, UI)
                test.eq(plugin(h).references.shell_bindings[1], UI)
                call(h, "update", { ui_app = "" })
                test.is_nil(call(h, "get_catalog").ui_app)
                call(h, "apply_schema", { declaration = {
                    families = { { code = "supplier_item", aspects = { "base" },
                        requirements = { { id = "web", require = { "base.label" } } } } },
                    remove = { plugins = { PLUGIN }, scopes = { SCOPE }, sources = { "supplier_compliance" } },
                } })
                local _, err = h.call("plugin_context", { plugin = PLUGIN })
                test.eq(err:details().code, "plugin_inactive")
                await_cleanup_failure(h, "Restore the plugin before detaching its attachment.")
            end)
            test.eq(call(h, "apply", { items = { item("AFTER-RESTORE") } }).outcomes[1].outcome, "created")
            fixture.await_plugin_job(h, 30, attachment)
            test.eq(count(h.id), 0)
            local _, stale = h.call("query", query)
            test.not_nil(stale)
        end)
        test.it("reports a Jobs failure and leaves deactivation pending while its deletion binding is absent", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h)
            put(h, "UNINSTALLED", "EU-802")
            settle(h, REPLICA)
            local attachment = assert(call(h, "plugin_context", { plugin = PLUGIN }).attachment_id)
            local request = { declaration = {
                families = { { code = "supplier_item", aspects = { "base" },
                    requirements = { { id = "web", require = { "base.label" } } } } },
                remove = { plugins = { PLUGIN }, scopes = { SCOPE }, sources = { "supplier_compliance" } },
            } }
            changed(PLUGIN, nil, nil, function()
                changed("app.compliance:attachment", nil, nil, function()
                    test.eq(plugin(h).title, "Supplier compliance")
                    local option_title
                    for _, option in ipairs(call(h, "schema_options").plugins) do
                        if option.plugin == PLUGIN then option_title = option.title end
                    end
                    test.eq(option_title, "Supplier compliance")
                    call(h, "plan_schema", request)
                    call(h, "apply_schema", request)
                    await_cleanup_failure(h, "Restore the package that provides the attachment deletion binding.")
                end)
            end)
            test.eq(call(h, "apply", { items = { item("AFTER-RESTORE") } }).outcomes[1].outcome, "created")
            fixture.await_plugin_job(h, 30, attachment)
            test.eq(count(h.id), 0)
        end)
        test.it("describes an admitted plugin once per installed registry revision across commands", function()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            idle_plugin_job(h.id)
            execute("CREATE TABLE IF NOT EXISTS pim_test_compliance_describes (actor_id TEXT NOT NULL)")
            local original = assert(registry.get("app.compliance:describe"))
            local data = copy(original.data)
            data.modules = { "sql", "security" }
            data.source = (data.source :: string):gsub("local function describe%(", [[local function record()
                local db = assert(require("sql").get("app:db"))
                local _, err = db:execute("INSERT INTO pim_test_compliance_describes (actor_id) VALUES ($1)",
                    { tostring(require("security").actor():id()) })
                db:release()
                assert(not err, tostring(err))
            end
            local function describe(]], 1):gsub("(local function describe%b())", "%1\n    record()", 1)
            test.not_nil((data.source :: string):find("    record()", 1, true))
            changed("app.compliance:describe", original.meta, data, function()
                for _ = 1, 3 do
                    call(h, "apply", { items = { { product = { sku = "MISSING" }, expect_version = "any" } } })
                end
                local db = assert(sql.get("app:db"))
                local rows, err = db:query("SELECT COUNT(*) AS n FROM pim_test_compliance_describes WHERE actor_id=$1", { h.actor:id() })
                db:release()
                test.eq(tonumber(assert(rows, tostring(err))[1].n), 1)
            end)
        end)

        test.it("returns a failed plugin update check before applying a command", function()
            local h = fixture.catalog({ bare = true })
            activate(h)
            settle(h, REPLICA)
            idle_plugin_job(h.id)
            local id = "app.compliance:describe"
            local original = assert(registry.get(id))
            local data = copy(original.data)
            data.source = [[return { describe = function()
                return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
                    message = "fixture refused plugin describe", details = { code = "fixture_describe_failed" } })
            end }]]
            local before = call(h, "get_catalog").last_event_seq
            changed(id, original.meta, data, function()
                local result, err = h.call("apply", { items = {
                    { product = { sku = "MISSING" }, expect_version = "any" },
                } })
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.is_true(err:retryable())
                test.eq(err:details().code, "fixture_describe_failed")
                test.eq(call(h, "get_catalog").last_event_seq, before)
            end)
        end)

        test.it("allows a family check to finish within the command budget", function()
            prepare_tables()
            local h = fixture.catalog({ bare = true })
            activate(h, "delayed")
            put(h, "DELAYED", "EU-123")
            local found = call(h, "get", { product = { sku = "DELAYED" } })
            test.eq(#found.readiness.web, 0)
        end)

        local failure_messages = {
            error = "supplier check failed",
            timeout = "supplier check exceeded its deadline",
            scalar = "returned no result",
            oversized = "returned oversized findings",
        }
        for _, mode in ipairs({ "error", "timeout", "scalar", "oversized" }) do
            test.it("records " .. mode .. " checks as unavailable without preventing an ordinary write", function()
                prepare_tables()
                local h = fixture.catalog({ bare = true })
                activate(h, mode)
                local pending = assert(h.async("apply", { items = { item("PROBE", "EU-123") } }))
                local timeout = time.after("1500ms")
                local result = channel.select({ pending:response():case_receive(), timeout:case_receive() })
                if result.channel == timeout then
                    pending:cancel()
                    error("a check exceeded its execution budget")
                end
                local reply = assert(pending:result()):data()
                test.eq(reply.outcomes[1].outcome, "created")
                local found = call(h, "get", { product = { sku = "PROBE" } })
                test.eq(found.readiness.web[1].code, "check_unavailable")
                test.eq(found.readiness.web[1].check, CHECK)
                test.not_nil(found.readiness.web[1].message:find(failure_messages[mode], 1, true))
            end)
        end

        for _, mode in ipairs({ "slow", "blocked" }) do
            test.it("returns a retryable command timeout for a " .. mode .. " check before append", function()
                prepare_tables()
                local h = fixture.catalog({ bare = true })
                activate(h, mode)
                call(h, "apply_schema", { declaration = { policy = { command_deadline_ms = 1000 } } })
                local before = call(h, "get_schema").as_of
                local result, err = h.call("apply", { items = { item("PROBE", "EU-123") } })
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.TIMEOUT)
                test.eq(err:details().code, "check_timeout")
                test.is_true(err:retryable())
                test.eq(call(h, "get_schema").as_of, before)
            end)
        end

    end)
end

return { run = test.run_cases(define) }
