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

local PLUGIN = "example.shelf.binding:plugin"
local SCOPE = "example.shelf.binding:stocked"
local TOOL = "example.shelf.traits:stocked_products"
local KIND = "example.shelf.binding:stock"
type Map = { [string]: unknown }

local function call(h: fixture.Handle, method: string, request: Map?): Map
    local result, err = h.call(method, request or {})
    assert(result, method .. ": " .. tostring(err))
    return result :: Map
end

local function shelf(h: fixture.Handle, method: string): Map
    for _, plugin in ipairs(call(h, method).plugins) do
        if plugin.plugin == PLUGIN then return plugin end
    end
    error(PLUGIN .. " is absent from " .. method)
end

local function await(check: () -> boolean, message: string)
    for _ = 1, 250 do
        if check() then return end
        time.sleep("20ms")
    end
    error(message)
end

local function rows(catalog_id: string): (integer, integer)
    local db = assert(sql.get("app:db"))
    local result, err = db:query([[SELECT
        (SELECT COUNT(*) FROM example_shelf_attachments WHERE catalog_id=$1) AS attachments,
        (SELECT COUNT(*) FROM example_shelf_stock WHERE catalog_id=$1) AS stock]], { catalog_id })
    assert(db:release())
    local row = assert(result, tostring(err))[1]
    return assert(math.tointeger(row.attachments)), assert(math.tointeger(row.stock))
end

local function cases()
    test.describe("Documented shelf plugin", function()
        test.it("installs, activates, projects and detaches the documented shelf plugin", function()
            local h = fixture.catalog({ bare = true, tools = true })
            local installed = shelf(h, "schema_options")
            test.is_true(installed.installed)
            test.is_false(installed.active)

            call(h, "apply_schema", { declaration = {
                plugins = { { use = PLUGIN } },
                aspects = { { namespace = "base", attributes = { { code = "label", type = "kickside.pim.types:text" } } } },
                families = { { code = "item", aspects = { "base", "shelf" },
                    requirements = { { id = "web", require = { "base.label" } } },
                    checks = { { check = "example.shelf.binding:bin_check", reads = { "shelf.bin" } } } } },
                scopes = { SCOPE },
                channels = { { id = "web", requirements = { "web" } } },
            } })
            local placement = shelf(h, "get_schema").placements[1]
            test.eq(placement.slot, "panel")
            test.eq(placement.target, "product")
            test.eq(placement.tag, "example-shelf-panel")
            test.eq(assert(registry.get("example.shelf.view:panel")).meta.tag_name, placement.tag)

            local applied = call(h, "apply", { items = {
                { product = { sku = "SHELVED" }, create = { family = "item" }, set = {
                    { attr = "base.label", value = "Shelved" },
                    { attr = "shelf.bin", value = " a-12 " },
                    { attr = "shelf.location", value = { ref = { "shelf.location", "main" } } },
                } },
                { product = { sku = "UNPLACED" }, create = { family = "item" }, set = {
                    { attr = "base.label", value = "Unplaced" },
                } },
            } })
            test.eq(applied.outcomes[1].outcome, "created")
            test.eq(applied.outcomes[2].outcome, "created")
            local invalid = call(h, "apply", { items = {
                { product = { sku = "UNKNOWN" }, create = { family = "item" }, set = {
                    { attr = "shelf.location", value = { ref = { "shelf.location", "missing" } } },
                } },
            } })
            test.eq(invalid.outcomes[1].outcome, "invalid")
            test.eq(invalid.outcomes[1].findings[1].code, "invalid_reference")
            local shelved = call(h, "get", { product = { sku = "SHELVED" } })
            test.eq(shelved.values["shelf.bin"].value, "A-12")
            test.eq(shelved.values["shelf.location"].value.ref[2], "main")
            local unplaced = call(h, "get", { product = { sku = "UNPLACED" } })
            test.eq(unplaced.readiness.web[1].code, "shelf_bin_missing")
            test.eq(unplaced.readiness.web[1].check, "example.shelf.binding:bin_check")

            local checked
            for _, event in ipairs(call(h, "events").events) do
                if event.type == "kickside.pim.events:product.created" and event.subject == "p:" .. unplaced.product.product_id then
                    local body = type(event.body) == "string" and assert(json.decode(event.body)) or event.body
                    checked = body.checks.findings["example.shelf.binding:bin_check"][1]
                end
            end
            test.eq(assert(checked).code, "shelf_bin_missing")

            local release = call(h, "release", { items = {
                { product = { sku = "SHELVED" }, expect_version = shelved.product.version },
            } }).outcomes[1]
            test.eq(release.outcome, "released")
            local snapshot = call(h, "get_release", { release_id = release.release_id }).release.snapshot
            test.eq(snapshot.links["shelf.location:main"].label, "Main stockroom")

            await(function()
                local lifecycle = shelf(h, "get_schema").lifecycle
                assert(lifecycle.state ~= "failed", tostring(lifecycle.error and lifecycle.error.message))
                return lifecycle.state == "ready"
            end, "shelf projection was not registered")
            local projection = call(h, "settle", { kind = KIND, projection_key = "kickside.pim.plugin:" .. PLUGIN })
            test.is_true(projection.done)
            test.eq(#call(h, "query").items, 2)
            local stock = call(h, "query", { scopes = { { id = SCOPE, where = { bin = { eq = "A-12" } } } } })
            test.eq(#stock.items, 1)
            test.eq(stock.items[1].sku, "SHELVED")
            local attachments, stock_rows = rows(h.id)
            test.eq(attachments, 1)
            test.eq(stock_rows, 1)

            agent_cases.check(h, fixture.catalog({ bare = true, tools = true }), PLUGIN, { TOOL }, {})
            local tool = assert(h.executor:call(TOOL, { catalog_id = h.id, bin = "A-12" }))
            test.eq(#tool.items, 1)
            test.eq(tool.items[1].sku, "SHELVED")

            local member = scoped.member()
            assert(call(h, "grant", { subject_id = member.id, mask = 1 }))
            local member_executor = funcs.new():with_actor(member.actor):with_scope(member.scope)
            local visible, tool_err = member_executor:call(TOOL, { catalog_id = h.id, bin = "A-12" })
            test.eq(assert(visible, tostring(tool_err)).items[1].sku, "SHELVED")

            local moved = call(h, "apply", { items = {
                { product = { sku = "SHELVED" }, expect_version = "any", set = { { attr = "shelf.bin", value = " b-2 " } } },
            } }).outcomes[1]
            test.eq(moved.outcome, "updated")
            test.is_true(call(h, "settle", { kind = KIND, projection_key = "kickside.pim.plugin:" .. PLUGIN }).done)
            test.eq(#call(h, "query", { scopes = { { id = SCOPE, where = { bin = { eq = "A-12" } } } } }).items, 0)

            call(h, "apply_schema", { declaration = {
                families = { { code = "item", aspects = { "base" }, requirements = { { id = "web", require = { "base.label" } } } } },
                remove = { plugins = { PLUGIN }, scopes = { SCOPE } },
            } })
            test.is_false(shelf(h, "get_schema").active)
            await(function()
                local attached, projected = rows(h.id)
                return attached == 0 and projected == 0
            end, "detached must delete stock and deletable must delete the attachment row")
        end)
    end)
end

return { run = function(options) return test.run_cases(cases)(options) end }
