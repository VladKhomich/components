-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Plugin manifests: a registry entry declares what a plugin is (its settings namespace,
-- config schema, template); per-board config is data, and effective config is the
-- board's value over the app's.
local test = require("test")
local manifests = require("manifests")
local rules = require("rules")
local schema = require("schema")
local plugin_views = require("plugin_views")
local types = require("types")
local sql = require("sql")
local fixture = require("fixture")
local steps = require("steps")

type Aspect = { namespace: string, attributes: { { code: string } } }

-- aspects reads the aspect list of a resolved fragment.
local function aspects(resolved: types.PluginSchema): { Aspect }
    return (resolved.fragment :: { [string]: unknown }).aspects :: { Aspect }
end

local function seed(board_id: string, fields: { { string } })
    local db = assert(sql.get("app:db"))
    assert(db:execute("CREATE TABLE IF NOT EXISTS app_plugin_fields (board_id TEXT NOT NULL, code TEXT NOT NULL, form TEXT NOT NULL)", {}))
    assert(db:execute("DELETE FROM app_plugin_fields WHERE board_id = $1", { board_id }))
    for _, f in ipairs(fields) do
        assert(db:execute("INSERT INTO app_plugin_fields (board_id, code, form) VALUES ($1, $2, $3)", { board_id, f[1], f[2] }))
    end
    db:release()
end

local function define()
    local extension_case = fixture.bare_profile() and test.it_skip or test.it
    test.describe("plugin manifests", function()
        extension_case("refuses secret annotations through schema applicators references and containers", function()
            for _, name in ipairs({ "anyOf", "oneOf", "allOf", "items", "additionalProperties", "ref", "recursive" }) do
                local _, err = manifests.load("app:secret_" .. name)
                test.not_nil(err, name)
                test.eq(err:kind(), errors.INVALID, name)
            end
        end)
        extension_case("refuses mapped id lists and an explicit noninteger revision", function()
            for id, code in pairs({ ["app:mapped_requires_plugin"] = "plugin_invalid", ["app:mapped_seams_plugin"] = "unknown_type", ["app:false_revision_plugin"] = "plugin_projection_invalid" }) do
                local value, err = manifests.load(id)
                test.is_nil(value, id); test.not_nil(err, id)
                test.eq(err:kind(), errors.INVALID); test.eq(err:details().code, code)
            end
        end)
        extension_case("uses unified declaration codes and preserves display metadata", function()
            local p = assert(manifests.load("app:contract_plugin"))
            test.eq(p.description, "Contract fixture")
            test.eq(p.icon, "puzzle")
            test.eq(p.category, "Testing")
            local views = assert(plugin_views.list("category-board", {}, {}, false, true))
            local view: types.PluginView? = nil
            for _, candidate in ipairs(views) do if candidate.plugin == "app:contract_plugin" then view = candidate end end
            test.eq(assert(view).category, "Testing")
            test.eq(p.projections[1].input, "state")
            test.eq(p.projections[1].revision, 2)
            test.eq(p.projections[2].input, "events")
            test.eq(p.projections[2].revision, 1)
            for id, code in pairs({ ["app:absent_plugin"] = "unknown_plugin", ["app:leaky_plugin"] = "plugin_invalid", ["app:numeric_category_plugin"] = "plugin_invalid" }) do
                local _, err = manifests.load(id)
                test.not_nil(err)
                test.eq(err:kind(), errors.INVALID)
                test.eq(err:details().code, code)
            end
        end)
        extension_case("validates only effective config and accepts unannotated property names", function()
            local p = assert(manifests.load("app:contract_plugin"))
            local config = assert(rules.effective(p, { nested = { token = "label", count = 3 } }, { nested = { token = "board", count = 2 } }))
            test.eq(config.nested.token, "board")
            local _, err = rules.effective(p, {}, { nested = { count = "wrong" } })
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_config_invalid")
            test.not_nil(err:details().plugin)
        end)
        extension_case("loads a manifest and refuses what is not one", function()
            local p = assert(manifests.load("app:shelf_plugin"))
            test.eq(p.id, "app:shelf_plugin")
            test.eq(p.settings, "app.shelf")
            test.eq(p.attachment, "app:work_attachment")
            test.not_nil(assert(p.schema).template)
            test.is_nil(assert(p.schema).provider)
            test.not_nil((manifests.load("app:bare_plugin")))
            for _, bad in ipairs({ "app:nope", "app:plugins_test", "app:leaky_plugin" }) do
                local _, err = manifests.load(bad)
                test.not_nil(err, bad)
            end
        end)

        extension_case("loads a schema source as a template or a provider and refuses other shapes", function()
            local provided = assert(manifests.load("app:fields_plugin"))
            test.eq(assert(provided.schema).provider, "app:fields_provider")
            test.is_nil(assert(manifests.load("app:bare_plugin")).schema)
            for _, bad in ipairs({ "app:two_sources_plugin", "app:string_template_plugin" }) do
                local _, err = manifests.load(bad)
                test.not_nil(err, bad)
            end
        end)

        extension_case("resolves a template as its own fragment with a stable digest and no version", function()
            local p = assert(manifests.load("app:shelf_plugin"))
            local resolved = assert(manifests.resolve_schema(p, { board_id = "o1", config = {} }))
            test.eq(aspects(resolved)[1].namespace, "shelf")
            test.is_nil(resolved.version)
            test.is_true(resolved.digest:match("^%x+$") ~= nil and #resolved.digest >= 32, resolved.digest)
            test.eq(assert(manifests.resolve_schema(p, { board_id = "o2", config = { location = "x" } })).digest, resolved.digest)
            test.is_nil((manifests.resolve_schema(assert(manifests.load("app:bare_plugin")), { board_id = "o1", config = {} })))
        end)

        test.it("digests a fragment by content, not by key order", function()
            local function manifest(fragment: types.JsonObject): types.Plugin
                return { id = "app:inline", manifest = "app:inline_custody", attachment = "app:work_attachment", interface_version = 1,
                    config_schema = { type = "object" }, schema = { template = fragment }, requires = {}, field_types = {}, placements = {}, operands = {}, ui_apps = {},
                    guards = {}, scopes = {}, search_resolvers = {}, preparers = {}, projections = {}, tools = {}, packs = {} }
            end
            local a = assert(manifests.resolve_schema(manifest({ aspects = { { namespace = "z", attributes = { { code = "k", type = "text", index = "key" } } } }, vocabularies = {} }),
                { board_id = "o", config = {} }))
            local b = assert(manifests.resolve_schema(manifest({ vocabularies = {}, aspects = { { attributes = { { index = "key", type = "text", code = "k" } }, namespace = "z" } } }),
                { board_id = "o", config = {} }))
            local c = assert(manifests.resolve_schema(manifest({ aspects = { { namespace = "z", attributes = { { code = "k", type = "text", index = "none" } } } }, vocabularies = {} }),
                { board_id = "o", config = {} }))
            test.eq(a.digest, b.digest)
            test.is_true(a.digest ~= c.digest)
        end)

        extension_case("resolves a provider under the caller with board, config and current", function()
            local first, second = fixture.board(), fixture.board()
            seed(first.id, { { "weight", "dec" }, { "colour", "text" } })
            seed(second.id, { { "size", "int" } })
            local id = "app:fields_plugin"
            local declaration = { plugins = { { use = id } } }
            local configured = { declaration = declaration, plugin_configs = { [id] = { prefix = "dyn" } } }
            steps.call(first, "apply_schema", configured)
            local schema = steps.call(first, "get_schema", {})
            local a = schema.plugins[1]
            local codes = {}
            for _, field in ipairs(schema.compiled.fields) do
                if field.plugin == id then codes[#codes + 1] = field.code end
            end
            table.sort(codes)
            test.eq(table.concat(codes, ","), "dyn_colour,dyn_weight")
            test.eq(a.version, "2:" .. first.actor:id() .. ":app:fields_plugin:none")
            test.is_true(#a.digest >= 32)
            steps.call(second, "apply_schema", { declaration = declaration })
            local b = steps.call(second, "get_schema", {}).plugins[1]
            test.eq(b.version, "1:" .. second.actor:id() .. ":app:fields_plugin:none")
            test.is_true(b.digest ~= a.digest)
            steps.call(first, "apply_schema", configured)
            local again = steps.call(first, "get_schema", {}).plugins[1]
            test.eq(again.version, "2:" .. first.actor:id() .. ":app:fields_plugin:" .. tostring(a.version))
            test.eq(again.digest, a.digest)
        end)

        extension_case("reports a failing or malformed provider as an error", function()
            local h = fixture.board()
            local _, failed = h.call("plan_schema", { declaration = { plugins = { { use = "app:failing_plugin" } } } })
            test.is_true(tostring(failed):find("field store is offline", 1, true) ~= nil, tostring(failed))
            local _, malformed = h.call("plan_schema", { declaration = { plugins = { { use = "app:malformed_plugin" } } } })
            test.is_true(tostring(malformed):find("fragment", 1, true) ~= nil, tostring(malformed))
            test.eq(steps.call(h, "get_schema", {}).generation, 1)
        end)

        extension_case("checks effective configuration with deployment values for required keys", function()
            local p = assert(manifests.load("app:shelf_plugin"))
            test.not_nil((rules.effective(p, { location = "WH1" }, {})))
            test.not_nil((rules.effective(p, { location = "WH1" }, { reorder_days = 3, auto_reorder = false })))
            for _, bad in ipairs({ { reorder_days = 0 }, { reorder_days = "3" }, { shelf = "x" }, { auto_reorder = "no" } } :: { types.JsonObject }) do
                local _, err = rules.effective(p, { location = "WH1" }, bad)
                test.not_nil(err)
            end
            local bare = assert(manifests.load("app:bare_plugin"))
            test.not_nil((rules.effective(bare, {}, {})))
            local _, err = rules.effective(bare, {}, { extra = 1 })
            test.not_nil(err)
        end)

        extension_case("refuses secret-shaped config at any depth", function()
            local _, err = manifests.load("app:leaky_plugin")
            test.is_true(tostring(err):find("config.auth.token", 1, true) ~= nil, tostring(err))
        end)

        extension_case("preserves deployment configuration names declared by the schema", function()
            local p = assert(manifests.load("app:bare_plugin"))
            p.config_schema = { type = "object", properties = { enabled = { type = "boolean" } }, additionalProperties = false }
            test.eq(assert(rules.effective(p, { enabled = true }, nil)).enabled, true)
        end)

        extension_case("accepts empty lists in config and effective config", function()
            local p = assert(manifests.load("app:listed_plugin"))
            test.not_nil((rules.effective(p, {}, { tags = {} })))
            local e = assert(rules.effective(p, { tags = { "a" } }, { tags = {} }))
            test.eq(#(e.tags :: { unknown }), 0)
        end)

        extension_case("refuses undeclared deployment properties in effective config", function()
            local p = assert(manifests.load("app:bare_plugin"))
            local _, err = rules.effective(p, { enabled = true }, nil)
            test.not_nil(err); test.eq(err:details().code, "plugin_config_invalid")
        end)

        extension_case("takes the board's values over the app's and keeps false as a value", function()
            local p = assert(manifests.load("app:shelf_plugin"))
            local app: types.JsonObject = { location = "WH1", reorder_days = 7, auto_reorder = true }
            local on = assert(rules.effective(p, app, { auto_reorder = false }))
            test.eq(on.location, "WH1")
            test.eq(on.reorder_days, 7)
            test.eq(on.auto_reorder, false)
            test.is_nil(on.enabled)
            local _, missing = rules.effective(p, { reorder_days = 3 }, nil)
            test.not_nil(missing)
            local _, invalid = rules.effective(p, { location = "WH1", reorder_days = -1 }, nil)
            test.not_nil(invalid)
        end)
    end)

    test.describe("field type seams", function()
        test.it("reads types from the plugin description", function()
            local list = assert(schema.describe_types("app:plugin", {
                { id = "app:text_type", form = "text", indexes = { "none", "key" } },
                { id = "app:configured_type", form = "text", config_schema = { type = "object" } },
            }))
            test.eq(list[1].form, "text")
            test.eq(#assert(list[1].indexes), 2)
            test.is_nil(list[1].config_schema)
            test.eq(assert(list[2].config_schema).type, "object")
        end)

        test.it("refuses a missing form and nonobject configuration schema", function()
            local descriptors = {
                { id = "app:formless_type" },
                { id = "app:listed_config_type", form = "text", config_schema = { type = "array" } },
            }
            for _, descriptor in ipairs(descriptors) do
                local _, err = schema.describe_types("app:plugin", { descriptor })
                test.eq(assert(err):kind(), errors.INVALID)
                test.eq(assert(err):details().code, "unknown_type")
            end
        end)

        test.it("refuses a type that names callbacks", function()
            local _, err = schema.describe_types("app:plugin", { { id = "app:callback_type", form = "text", normalize = "app:fields_resolve" } })
            test.eq(assert(err):details().code, "plugin_type_callbacks_unsupported")
        end)
    end)
end

return { run = test.run_cases(define) }
