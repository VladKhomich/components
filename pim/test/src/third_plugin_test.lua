-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local agent_cases = require("agent_cases")
local scoped = require("scoped")
local funcs = require("funcs")
local json = require("json")
local registry = require("registry")
local sql = require("sql")
local time = require("time")

local BINDING = "example.third.binding:"
local PLUGIN = BINDING .. "plugin"
local CHECK = BINDING .. "code_check"
local SCOPE = BINDING .. "sampled"
local KIND = BINDING .. "samples"
local FEED = BINDING .. "feed"
local APP = BINDING .. "catalog_app"
local PACK = BINDING .. "inspection_pack"
local VIEW = "example.third.view:inspection"
local READ_TOOL = "example.third.traits:sampled_products"
local WRITE_TOOL = "example.third.traits:record_sample"
local EVENT = "example.third.events:sample.recorded"
local PORT = "example.third.events:sample_recorded_port"
type Map = { [string]: unknown }

local function call(h: fixture.Handle, method: string, request: Map?): Map
    local result, err = h.call(method, request or {})
    return assert(result, method .. ": " .. tostring(err)) :: Map
end

local function named(entries: { Map }, key: string, id: string): Map
    for _, entry in ipairs(entries) do
        if entry[key] == id then return entry end
    end
    error(id .. " is absent from " .. key)
end

local function await_ready(h: fixture.Handle): Map
    local deadline = time.now():add(time.parse_duration("5s"))
    repeat
        local plugin = named(call(h, "get_schema").plugins, "plugin", PLUGIN)
        local lifecycle = plugin.lifecycle
        assert(lifecycle.state ~= "failed", tostring(lifecycle.error and lifecycle.error.message))
        if lifecycle.state == "ready" then return plugin end
        time.sleep("20ms")
    until not time.now():before(deadline)
    error("inspection plugin did not become ready")
end

local function fixture_rows(catalog_id: string): (integer, integer)
    local db = assert(sql.get("app:db"))
    local result, err = db:query([[SELECT
        (SELECT COUNT(*) FROM example_third_attachment WHERE catalog_id=$1) AS attachments,
        (SELECT COUNT(*) FROM example_third_sample WHERE catalog_id=$1) AS samples]], { catalog_id })
    assert(db:release())
    local row = assert(result, tostring(err))[1]
    return assert(math.tointeger(row.attachments)), assert(math.tointeger(row.samples))
end

local function cases()
    test.describe("Standalone inspection plugin", function()
        test.it("discovers the app and pack and selects the app on catalog creation", function()
            local h = fixture.catalog({ bare = true })
            local options = call(h, "schema_options")
            local plugin = named(options.plugins, "plugin", PLUGIN)
            test.is_true(plugin.installed)
            test.is_false(plugin.active)
            local tag = assert(registry.get(VIEW)).meta.tag_name
            test.eq(named(options.ui_apps, "id", APP).component, tag)
            test.eq(named(options.packs, "id", PACK).ui_app, APP)
            local session = scoped.member()
            local id = assert(session.call("create", { idempotency_key = "inspection-pack", pack = PACK })).catalog_id
            test.eq(assert(session.call("get_catalog", {}, id)).ui_app, APP)
        end)

        test.it("installs every seam, projects a published port event and clears its own rows on detach", function()
            local h = fixture.catalog({ bare = true, tools = true })
            local declaration = {
                plugins = { { use = PLUGIN } },
                families = { { code = "item", aspects = { "inspection" },
                    requirements = { { id = "web", require = { "inspection.label" } } },
                    checks = { { check = CHECK, reads = { "inspection.code" } } } } },
                scopes = { SCOPE },
                channels = { { id = "web", requirements = { "web" } } },
            }
            local _, config_err = h.call("apply_schema", {
                declaration = declaration, plugin_configs = { [PLUGIN] = { label = "blocked" } },
            })
            test.eq(assert(config_err):details().code, "plugin_config_invalid")
            test.is_false(named(call(h, "schema_options").plugins, "plugin", PLUGIN).active)
            call(h, "apply_schema", { declaration = declaration })
            local plugin = await_ready(h)
            test.eq(plugin.placements[1].tag, assert(registry.get(VIEW)).meta.tag_name)
            test.eq(plugin.placements[1].slot, "panel")
            local context = call(h, "plugin_context", { plugin = PLUGIN })
            test.not_nil(context.attachment_id)
            test.eq(context.config.label, "Bench")

            local applied = call(h, "apply", { items = {
                { product = { sku = "SAMPLED" }, create = { family = "item" }, set = {
                    { attr = "inspection.code", value = " ab-12 " },
                    { attr = "inspection.site", value = { ref = { "inspection.site", "lab" } } },
                } },
                { product = { sku = "UNSAMPLED" }, create = { family = "item" } },
            } })
            test.eq(applied.outcomes[1].outcome, "created")
            test.eq(applied.outcomes[2].outcome, "created")
            local valid = call(h, "get", { product = { sku = "SAMPLED" } })
            test.eq(valid.values["inspection.code"].value, "AB-12")
            test.eq(valid.values["inspection.label"].value, "Bench")
            local invalid = call(h, "apply", { items = {
                { product = { sku = "BAD-CODE" }, create = { family = "item" },
                    set = { { attr = "inspection.code", value = "bad!" } } },
            } })
            test.eq(invalid.outcomes[1].outcome, "invalid")
            local unsampled = call(h, "get", { product = { sku = "UNSAMPLED" } })
            test.eq(unsampled.readiness.web[1].code, "inspection_code_missing")
            local released = call(h, "release", { items = {
                { product = { sku = "SAMPLED" }, expect_version = valid.product.version },
            } }).outcomes[1]
            test.eq(released.outcome, "released")
            local snapshot = call(h, "get_release", { release_id = released.release_id }).release.snapshot
            test.eq(snapshot.links["inspection.site:lab"].label, "Inspection lab")

            local port = assert(registry.get(PORT))
            test.eq(port.meta.type, "kickside.automation.port")
            test.eq(port.data.binding, BINDING .. "attachment")
            test.eq(port.data.event, EVENT)
            local event_type = assert(registry.get(EVENT))
            test.eq(event_type.meta.output_kind, BINDING .. "attachment")
            local attachment = assert(registry.get(event_type.meta.output_kind))
            test.eq(attachment.meta.events.output[1].type, EVENT)
            test.is_true(attachment.meta.events.output[1].system_only)

            local filter = { scopes = { { id = SCOPE, where = { sku = { eq = "SAMPLED" } } } } }
            test.eq(#call(h, "query", filter).items, 0)
            local member = scoped.member()
            call(h, "grant", { subject_id = member.id, mask = 1 })
            local member_exec = funcs.new():with_actor(member.actor):with_scope(member.scope)
            local request = { catalog_id = h.id, sku = "SAMPLED" }
            local _, denied = member_exec:call(WRITE_TOOL, request)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local writer = scoped.member()
            call(h, "grant", { subject_id = writer.id, mask = 3 })
            local writer_exec = funcs.new():with_actor(writer.actor):with_scope(writer.scope)
            for _ = 1, 2 do
                local written, err = writer_exec:call(WRITE_TOOL, request)
                assert(written, tostring(err))
            end
            local projected = assert(h.executor:call("app:pim_call", { op = "settle", catalog_id = context.attachment_id, request = { kind = KIND, projection_key = KIND } }))
            test.is_true(projected.done)
            for _, event in ipairs(call(h, "events").events) do test.is_false(event.type == EVENT) end
            local count = 0
            for _, event in ipairs(assert(h.executor:call("app:pim_call", { op = "events", catalog_id = context.attachment_id })).events) do
                if event.type == EVENT then
                    local body = type(event.body) == "string" and assert(json.decode(event.body)) or event.body
                    test.eq(body.product_id, valid.product.product_id)
                    count = count + 1
                end
            end
            test.eq(count, 1)
            test.is_true(call(h, "settle", { kind = FEED, projection_key = "kickside.pim.plugin:" .. PLUGIN }).done)
            local page = call(h, "plugin_feed", { plugin = PLUGIN, kind = FEED })
            test.eq(#page.changes, 2)
            test.is_true(page.done)
            test.eq(#call(h, "query", filter).items, 1)
            agent_cases.check(h, fixture.catalog({ bare = true, tools = true }), PLUGIN, { READ_TOOL }, { WRITE_TOOL })
            local sampled, tool_err = member_exec:call(READ_TOOL, request)
            test.eq(assert(sampled, tostring(tool_err)).items[1].sku, "SAMPLED")
            local attachments, samples = fixture_rows(h.id)
            test.eq(attachments, 1)
            test.eq(samples, 1)

            call(h, "apply_schema", { declaration = {
                aspects = { { namespace = "base", attributes = { { code = "label", type = "kickside.pim.types:text" } } } },
                families = { { code = "item", aspects = { "base" }, requirements = { { id = "web", require = { "base.label" } } } } },
                remove = { plugins = { PLUGIN }, scopes = { SCOPE } },
            } })
            test.is_false(named(call(h, "get_schema").plugins, "plugin", PLUGIN).active)
            local deadline = time.now():add(time.parse_duration("5s"))
            repeat
                attachments, samples = fixture_rows(h.id)
                if attachments == 0 and samples == 0 then return end
                time.sleep("20ms")
            until not time.now():before(deadline)
            error("inspection plugin rows remained after detach")
        end)
    end)
end

return { run = test.run_cases(cases) }
