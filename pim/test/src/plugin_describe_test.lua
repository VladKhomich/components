-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local plugin_shape = require("plugin_shape")
local plugin_schema = require("plugin_schema")
local types = require("types")
local contract = require("contract")
local fixture = require("fixture")
local registry = require("registry")

local function describe(id: string): (types.Described?, error?)
    local definition = assert(contract.get("kickside.pim:plugin"))
    local binding, err = definition:open(id)
    if err then return nil, err end
    local value, read_err = binding:describe({})
    if read_err then return nil, read_err end
    local entry, shape_err = plugin_shape.describe(id, value)
    if shape_err or not entry then return nil, shape_err end
    local source, source_err = plugin_schema.parse(id, value.schema)
    if source_err then return nil, source_err end
    entry.schema = source
    return entry, nil
end

local function define()
    test.describe("plugin descriptions", function()
        test.it("returns a refused description cache write to the caller", function()
            local h = fixture.catalog({ bare = true })
            local id = "kickside.pim.plugins:catalog"
            local original = assert(registry.get(id))
            local data = {}
            for key, value in pairs(original.data) do data[key] = value end
            local source, injected = (data.source :: string):gsub('local store = require%("store"%)', [[
                local runtime_store = require("store")
                local store = { get = function(name)
                    local cache, err = runtime_store.get(name)
                    if err then return nil, err end
                    return {
                        get = function(_, key) return cache:get(key) end,
                        release = function() return cache:release() end,
                        set = function()
                            return nil, errors.new({ kind = errors.PERMISSION_DENIED, retryable = false,
                                message = "fixture refused cache write", details = { marker = "cache refusal" } })
                        end,
                    }, nil
                end }
            ]], 1)
            test.eq(injected, 1)
            data.source = source
            local update = assert(registry.snapshot()):changes()
            update:update({ id = id, kind = original.kind, meta = original.meta, data = data })
            assert(not select(2, update:apply()))
            local ok, err = pcall(function()
                local out, refused = h.call("schema_options", {})
                test.is_nil(out)
                test.eq(assert(refused):kind(), errors.PERMISSION_DENIED, tostring(refused))
                test.eq(refused:details().code, "plugin_cache_unavailable")
                test.eq(refused:details().marker, "cache refusal")
            end)
            local restore = assert(registry.snapshot()):changes()
            restore:update({ id = id, kind = original.kind, meta = original.meta, data = original.data })
            assert(not select(2, restore:apply()))
            assert(ok, tostring(err))
        end)

        test.it("rejects plugin claims for built-in link kinds", function()
            for _, kind in ipairs({ "asset", "component" }) do
                local described, err = plugin_shape.describe("app:link_probe", {
                    interface_version = 1, title = "Link probe", attachment = "app:attachment",
                    manifest = "app:link_probe_manifest",
                    link_kinds = { { kind = kind, title = "Host link", binding = "app:link" } },
                })
                test.is_nil(described)
                test.eq(assert(err):kind(), errors.INVALID)
                test.eq(err:details().field, "link_kinds")
            end
        end)

        test.it("rejects a type id outside the plugin namespace", function()
            local described, err = plugin_shape.describe("app:foreign_type_probe", {
                interface_version = 1, title = "Foreign type probe", attachment = "app:attachment",
                manifest = "app:foreign_type_probe_manifest",
                types = { { id = "foreign:color", title = "Color", form = "text" } },
            })
            test.is_nil(described)
            test.eq(assert(err):details().code, "plugin_seam_foreign")
        end)

        test.it("rejects malformed type shape and check revisions", function()
            local raw: types.JsonObject = { interface_version = 1, title = "Shape probe", attachment = "app:attachment",
                manifest = "app:shape_probe_manifest" }
            for _, entry in ipairs({
                { id = "app:sample", title = "Missing form" },
                { id = "app:sample", title = "Function map", form = "text", functions = { normalize = "app:probe" } },
                { id = "app:sample", title = "Empty binding", form = "text", functions = "" },
                { id = "app:sample", title = "Array config", form = "text", config_schema = { type = "array" } },
            }) do
                raw.types = { entry }
                local value, err = plugin_shape.describe("app:shape_probe", raw)
                test.is_nil(value)
                test.eq(assert(err):details().field, "types", entry.title)
            end
            raw.types = nil
            for _, revision in ipairs({ 0, 1.5, "1" }) do
                raw.checks = { { id = "app:sample", title = "Check", revision = revision } }
                local value, err = plugin_shape.describe("app:shape_probe", raw)
                test.is_nil(value)
                test.eq(assert(err):details().field, "checks")
            end
        end)

        test.it("loads interface version one", function()
            test.eq(assert(describe("app:probe_bare_plugin")).interface_version, 1)
            test.eq(assert(describe("app:probe_version_one_plugin")).interface_version, 1)
        end)

        test.it("checks scope filter shapes and binding provenance", function()
            local raw: types.JsonObject = { interface_version = 1, title = "Scope probe", attachment = "app:attachment",
                manifest = "app:scope_probe_manifest" }
            for _, bad in ipairs({
                { id = "app:sample", access = "owner", filters = {} },
                { id = "app:sample", access = "read", filters = { available = { type = "float", ops = { "eq" } } } },
                { id = "app:sample", access = "read", filters = { available = { type = "integer", ops = { "like" } } } },
                { id = "app:sample", access = "read", filters = { ["available)"] = { type = "integer", ops = { "eq" } } } },
                { id = "foreign:sample", access = "read", filters = {} },
            }) do
                bad.title = "Sample"
                raw.scopes = { bad }
                local value, err = plugin_shape.describe("app:scope_probe", raw)
                test.is_nil(value)
                test.eq(assert(err):details().field, "scopes")
            end
        end)

        test.it("rejects unsupported interface versions before validating the rest of the description", function()
            for _, suffix in ipairs({ "future", "string", "false" }) do
                local id = "app:probe_version_" .. suffix .. "_plugin"
                local plugin, err = describe(id)
                test.is_nil(plugin, id)
                test.not_nil(err, id)
                test.eq(err:kind(), errors.INVALID)
                test.eq(err:details().code, "plugin_interface_version_unsupported")
                test.eq(err:details().plugin, id)
            end
        end)

        test.it("loads declared state input and positive projection revisions", function()
            local p, err = describe("app:state_plugin")
            test.is_nil(err, tostring(err))
            test.eq(p.projections[1].input, "state")
            test.eq(p.projections[1].revision, 2)
        end)

        test.it("validates configuration without deployment activation", function()
            local plugin = assert(describe("app:probe_shelf_plugin"))
            local value, err = plugin_shape.config(plugin, { location = "WH0", reorder_days = 14 }, { location = "WH7" })
            test.is_nil(err)
            test.eq(value.location, "WH7")
            test.eq(value.reorder_days, 14)
            test.is_nil(value.enabled)
            local refused, invalid = plugin_shape.config(plugin, { location = "WH0", reorder_days = 14 }, { location = 4 })
            test.is_nil(refused)
            test.eq(invalid:kind(), errors.INVALID)
            test.eq(invalid:details().code, "plugin_config_invalid")
        end)

        test.it("requires an attachment declaration with a structured field error", function()
            local value, err = describe("app:probe_unattached_plugin")
            test.is_nil(value)
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_invalid")
            test.eq(err:details().field, "attachment")
        end)

        test.it("rejects secret annotations in composition and definition schemas", function()
            for _, suffix in ipairs({ "allof", "anyof", "oneof", "defs", "definitions", "ref", "tuple", "additional" }) do
                local value, err = describe("app:probe_secret_" .. suffix)
                test.is_nil(value, suffix)
                test.not_nil(err, suffix)
                test.eq(err:kind(), errors.INVALID)
                test.eq(err:details().code, "plugin_invalid")
                test.eq(err:details().field, "config_schema")
            end
        end)

        for _, suffix in ipairs({ "uri_ref", "array_ref", "dependencies", "content" }) do
            test.it("rejects secret annotations through " .. suffix .. " schemas", function()
                local value, err = describe("app:probe_secret_" .. suffix)
                test.is_nil(value)
                test.not_nil(err)
                test.eq(err:kind(), errors.INVALID)
                test.eq(err:details().code, "plugin_invalid")
                test.eq(err:details().field, "config_schema")
            end)
        end

        test.it("accepts recursive public schemas and names without secret annotations", function()
            local value, err = describe("app:probe_public_recursive")
            test.is_nil(err)
            test.not_nil(value)
        end)

        test.it("loads dependencies and type identities and rejects malformed contribution lists", function()
            local plugin = assert(describe("app:probe_owned_plugin"))
            test.eq(plugin.requires[1], "app:probe_bare_plugin")
            test.eq(plugin.types[1].id, "app:probe_type")
            for _, suffix in ipairs({ "requires", "link_kinds" }) do
                local value, err = describe("app:probe_bad_" .. suffix)
                test.is_nil(value)
                test.eq(err:kind(), errors.INVALID)
                test.eq(err:details().code, "plugin_invalid")
                test.eq(err:details().field, suffix)
            end
        end)

        test.it("admits projection references and rejects malformed declarations", function()
            for _, id in ipairs({ "app:missing_worker_plugin", "app:wrong_worker_plugin", "app:scoped_worker_plugin" }) do
                local plugin, err = describe(id)
                test.is_nil(err, tostring(err))
                test.not_nil(plugin.projections[1].worker)
            end
            local value, err = describe("app:malformed_projection_plugin")
            test.is_nil(value)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_projection_invalid")
            test.eq(err:details().field, "projections")
            test.is_false(err:retryable())
        end)

        test.it("loads a describe response and refuses other entries", function()
            local p = assert(describe("app:probe_shelf_plugin"))
            test.eq(p.id, "app:probe_shelf_plugin")
            test.eq(p.settings, "app.probe_shelf")
            test.eq(p.category, "Stock")
            test.eq(p.attachment, "app:probe_shelf_attachment")
            test.not_nil(assert(p.schema).template)
            test.is_nil(assert(p.schema).provider)
            test.not_nil((describe("app:probe_bare_plugin")))
            for _, bad in ipairs({ "app:nope", "app:plugin_describe_test", "app:probe_leaky_plugin", "app:probe_numeric_category_plugin" }) do
                local _, err = describe(bad)
                test.not_nil(err, bad)
            end
        end)

        test.it("loads a schema source as a template or a provider and refuses other shapes", function()
            local provided = assert(describe("app:probe_fields_plugin"))
            test.eq(assert(provided.schema).provider, "app:probe_fields_provider")
            test.is_nil(assert(describe("app:probe_bare_plugin")).schema)
            for _, bad in ipairs({ "app:probe_two_sources_plugin", "app:probe_string_template_plugin" }) do
                local _, err = describe(bad)
                test.not_nil(err, bad)
            end
        end)




        test.it("reports a failing or malformed provider as an error", function()
            local h = fixture.catalog({ bare = true })
            for _, case in ipairs({
                { id = "app:probe_failing_plugin", kind = errors.UNAVAILABLE, code = "field_store_unavailable" },
                { id = "app:probe_malformed_plugin", kind = errors.INTERNAL, code = "internal" },
            }) do
                local result, err = h.call("apply_schema", { declaration = { plugins = { { use = case.id } } } })
                test.is_nil(result)
                test.eq(assert(err):kind(), case.kind)
                test.eq(err:details().code, case.code)
            end
        end)

        test.it("checks effective configuration including required keys", function()
            local p = assert(describe("app:probe_shelf_plugin"))
            test.not_nil(plugin_shape.config(p, { location = "WH1" }, {}))
            test.not_nil(plugin_shape.config(p, { location = "WH1" }, { reorder_days = 3, auto_reorder = false }))
            for _, bad in ipairs({ { reorder_days = 0 }, { reorder_days = "3" }, { shelf = "x" }, { auto_reorder = "no" } } :: { types.JsonObject }) do
                local value, err = plugin_shape.config(p, { location = "WH1" }, bad)
                test.is_nil(value)
                test.eq(err:details().code, "plugin_config_invalid")
            end
            local bare = assert(describe("app:probe_bare_plugin"))
            test.not_nil(plugin_shape.config(bare, {}, {}))
            local value, err = plugin_shape.config(bare, {}, { unexpected = 1 })
            test.is_nil(value)
            test.eq(err:details().code, "plugin_config_invalid")
        end)

        test.it("lists admitted descriptions and their tools", function()
            local h = fixture.catalog({ bare = true })
            local options = assert(h.call("schema_options", {}))
            local found
            for _, plugin in ipairs(options.plugins) do
                if plugin.plugin == "app.compliance:plugin" then found = plugin end
            end
            test.not_nil(found)
            test.eq(found.tools[1], "app.compliance:approved_items")
        end)

        test.it("refuses secret-shaped config at any depth", function()
            local value, err = describe("app:probe_leaky_plugin")
            test.is_nil(value)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_invalid")
            test.is_false(err:retryable())
            test.is_true(tostring(err):find("config.auth.token", 1, true) ~= nil, tostring(err))
        end)

        test.it("accepts empty lists in config and effective config", function()
            local p = assert(describe("app:probe_listed_plugin"))
            local e = assert(plugin_shape.config(p, { tags = { "a" } }, { tags = {} }))
            test.eq(#(e.tags :: { unknown }), 0)
        end)

        test.it("rejects deployment values outside the declared configuration", function()
            local p = assert(describe("app:probe_bare_plugin"))
            local e, err = plugin_shape.config(p, { enabled = true }, nil)
            test.is_nil(e)
            test.eq(err:details().code, "plugin_config_invalid")
        end)

        test.it("takes the catalog's values over the app's and keeps false as a value", function()
            local p = assert(describe("app:probe_shelf_plugin"))
            local app: types.JsonObject = { location = "WH1", reorder_days = 7, auto_reorder = true }
            local config = assert(plugin_shape.config(p, app, { auto_reorder = false }))
            test.eq(config.location, "WH1")
            test.eq(config.reorder_days, 7)
            test.eq(config.auto_reorder, false)
            local _, missing = plugin_shape.config(p, { reorder_days = 3 }, {})
            test.not_nil(missing)
            local _, invalid = plugin_shape.config(p, { location = "WH1", reorder_days = -1 }, {})
            test.not_nil(invalid)
        end)

    end)
end

return { run = test.run_cases(define) }
