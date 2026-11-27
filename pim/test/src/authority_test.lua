-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local funcs = require("funcs")
local database = require("database")
local catalog_repo = require("catalog_repo")
local security = require("security")
local registry = require("registry")
local values = require("values")
local M = {}
local callbacks = {
    "kickside.pim.persist:projection", "kickside.pim.binding:projection_committed",
    "kickside.pim.jobs:plugins_batch","kickside.pim.jobs:import","kickside.pim.jobs:import_batch",
    "kickside.pim.jobs:rebuild",
    "kickside.pim.jobs:term_merge", "kickside.pim.jobs:release_model",
    "kickside.pim.jobs:owner", "kickside.pim.binding:delete_func", "kickside.pim.migrations:01_catalog", "kickside.pim.jobs:rebuild_batch", "kickside.pim.jobs:checks", "kickside.pim.jobs:checks_batch", "kickside.pim.jobs:term_merge_batch", "kickside.pim.jobs:release_model_batch",
}
local function call(member: scoped.Session, scope: security.Scope, id: string, input: unknown, action: string?): (unknown, error?)
    local caller = assert(security.policy("app:caller_only"))
    return funcs.new():with_actor(member.actor):with_scope(scope:with(caller)):call("app:direct_call", { id = id, input = input, action = action })
end
local function define()
    test.describe("platform callback authority", function()
        test.it("admits plugin opens through the declared binding and job frames", function()
            local frames = {
                binding = { "create", "plan_schema", "apply_schema", "configure_plugin", "update", "apply",
                    "propose", "decide", "release", "query", "explain", "get_schema", "schema_options",
                    "plugin_context", "plugin_feed", "import_into", "trait_build", "trait_build_reads",
                    "adopt_asset", "rebuild", "withdraw" },
                jobs = { "plugins_batch", "plugins_reconcile", "checks_batch", "term_merge_batch",
                    "release_model_batch", "import_batch" },
            }
            local session = scoped.member()
            local probe = assert(security.policy("app:plugin_open_probe_authority"))
            for namespace, names in pairs(frames) do
                for _, name in ipairs(names) do
                    local id = "kickside.pim." .. namespace .. ":" .. name
                    local frame = assert(registry.get(id)).data.security
                    local groups, policies = {}, {}
                    for _, group in ipairs(frame.groups or {}) do groups[group] = true end
                    for _, policy in ipairs(frame.policies or {}) do policies[policy] = true end
                    test.is_true(groups["kickside.pim.security:plugins"] == true, id)
                    test.is_true(policies["kickside.pim.security:plugin_calls"] == true, id)
                    local scope = assert(security.named_scope("kickside.pim.security:plugins"))
                        :with(assert(security.policy("kickside.pim.security:plugin_calls"))):with(probe)
                    local binding, err = funcs.new():with_actor(session.actor):with_scope(scope)
                        :call("app:plugin_open_nogroup", { binding = "app:shelf_plugin" })
                    test.is_nil(err, id .. " " .. tostring(err))
                    test.is_true(binding == true, id)
                end
            end
            local plain = assert(registry.get("kickside.pim.binding:list_history")).data.security
            test.is_nil(plain.groups)
            local binding, err = funcs.new():with_actor(session.actor):with_scope(session.scope:with(probe))
                :call("app:plugin_open_nogroup", { binding = "app:shelf_plugin" })
            test.is_nil(err, tostring(err))
            test.is_true(binding == false)
        end)

        test.it("grants catalog metadata authority through an exact platform entry", function()
            local entry = assert(registry.get("kickside.pim.security:catalog_public_meta"))
            test.is_true(entry.meta.service_only)
            test.eq(entry.data.policy.actions, "component.runtime_meta.write")
            test.eq(#entry.data.policy.conditions, 1)
            local condition = entry.data.policy.conditions[1]
            test.eq(condition.field, "meta.impl_id")
            test.eq(condition.operator, "eq")
            test.eq(condition.value, "kickside.pim.binding:catalog")
        end)
        for _, id in ipairs(callbacks) do
            test.it("reserves " .. id .. " for platform dispatch", function()
                local member = scoped.member()
                test.is_true(member.scope:evaluate(member.actor, "funcs.call", id) ~= "allow")
                local _, err = call(member, member.scope, id, {})
                test.not_nil(err)
                test.eq(err:kind(), errors.PERMISSION_DENIED)
            end)
        end
        test.it("reserves direct catalog metadata publication for its callers", function()
            local member = scoped.member()
            local id = "kickside.pim.binding:publish_meta"
            test.eq(member.scope:evaluate(member.actor, "funcs.call", id), "undefined")
            local policy = assert(security.policy("kickside.pim.security:publish_meta_call"))
            test.eq(policy:evaluate(member.actor, "funcs.call", id), "allow")
            test.eq(policy:evaluate(member.actor, "funcs.call", "kickside.pim.binding:apply"), "undefined")
        end)
        local publish = assert(security.policy("kickside.pim.security:publish_meta_call"))
        test.it("reports a missing catalog id from metadata publication", function()
            local member = scoped.member()
            local out, err = call(member, member.scope:with(publish), "kickside.pim.binding:publish_meta", {})
            test.is_nil(out)
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "catalog_id_required")
        end)
        local storage = assert(security.policy("kickside.pim.security:catalog_registry"))
        for _, helper in ipairs({
            { id = "kickside.pim.binding:publish_meta", input_key = "thread_id" },
            { id = "plugin configuration", input_key = "catalog_id", operation = "configure_plugin" },
        }) do
            test.it("refuses " .. helper.id .. " without catalog access and preserves stored state", function()
                local owner, stranger = scoped.member(), scoped.member()
                local h = scoped.catalog(owner)
                assert(call(owner, owner.scope:with(publish), "kickside.pim.binding:publish_meta", { thread_id = h.id }))
                local db = assert(database.open())
                local before = assert(catalog_repo.get(db, h.id))
                db:release()
                local meta = assert(h.call("component_meta", {}))
                local projections = assert(h.call("plugin_projections", {}))
                local out, err
                if helper.operation then
                    out, err = call(stranger, stranger.scope:with(storage), "app:pim_call",
                        { op = helper.operation, catalog_id = h.id, request = { plugin = "app:state_plugin", config = {} } })
                else out, err = call(stranger, stranger.scope:with(publish), helper.id, { [helper.input_key] = h.id }) end
                test.is_nil(out)
                test.not_nil(err)
                test.eq(err:kind(), errors.PERMISSION_DENIED)
                db = assert(database.open())
                test.eq(values.canonical(assert(catalog_repo.get(db, h.id))), values.canonical(before))
                db:release()
                test.eq(values.canonical(assert(h.call("component_meta", {}))), values.canonical(meta))
                test.eq(values.canonical(assert(h.call("plugin_projections", {}))), values.canonical(projections))
            end)
            test.it("keeps stored catalog state authoritative through " .. helper.id, function()
                local member = scoped.member()
                local h = scoped.catalog(member)
                assert(h.call("apply", { items = { { product = { sku = "COUNTS" }, create = { family = "footwear" } } } }))
                assert(h.call("settle", {}))
                assert(call(member, member.scope:with(publish), "kickside.pim.binding:publish_meta", { thread_id = h.id }))
                local db = assert(database.open())
                local before = assert(catalog_repo.get(db, h.id))
                db:release()
                local meta = assert(h.call("component_meta", {}))
                test.eq(tonumber(meta.product_count), before.product_count)
                test.eq(tonumber(meta.item_count), before.item_count)
                test.eq(tonumber(meta.generation), before.generation)
                local projections = assert(h.call("plugin_projections", {}))
                for _, projection in ipairs(projections.projections) do
                    test.is_true(projection.projection_key:sub(1, #"kickside.pim.plugin:") ~= "kickside.pim.plugin:")
                end
                test.eq(next(before.compiled.plugins), nil)
                local payload = { [helper.input_key] = h.id, product_count = 999, plugins = { fabricated = { enabled = true } } }
                local out, err
                if helper.operation then
                    out, err = call(member, member.scope:with(storage), "app:pim_call",
                        { op = helper.operation, catalog_id = h.id, request = payload })
                    test.is_nil(out)
                    test.eq(assert(err):kind(), errors.INVALID)
                    test.eq(err:details().code, "invalid_request")
                else
                    out, err = call(member, member.scope:with(publish), helper.id, payload)
                    test.is_nil(err, tostring(err))
                    test.is_true(assert(out).published)
                end
                db = assert(database.open())
                test.eq(values.canonical(assert(catalog_repo.get(db, h.id))), values.canonical(before))
                db:release()
                local after = assert(h.call("component_meta", {}))
                test.eq(tonumber(after.product_count), before.product_count)
                test.eq(tonumber(after.item_count), before.item_count)
                test.eq(tonumber(after.generation), before.generation)
                test.eq(values.canonical(after), values.canonical(meta))
                test.eq(values.canonical(assert(h.call("plugin_projections", {}))), values.canonical(projections))
            end)
        end
        test.it("requires tool access to invoke discoverable traits and their builders", function()
            local member = scoped.member()
            local enabled = member.scope:with(assert(security.policy("kickside.pim.security:tool_access")))
            for _, id in ipairs({ "kickside.pim.traits:pim_readonly", "kickside.pim.traits:pim_trait", "kickside.pim.traits:pim_admin", "kickside.pim.binding:trait_build", "kickside.pim.binding:trait_build_reads" }) do
                for _, action in ipairs({ "registry.get", "registry.find", "funcs.call" }) do
                    local discovery = action ~= "funcs.call" and id:match("^kickside%.pim%.traits:")
                    test.eq(member.scope:evaluate(member.actor, action, id), discovery and "allow" or "undefined", id .. " " .. action)
                    test.eq(enabled:evaluate(member.actor, action, id), "allow")
                end
                local entry, err = call(member, enabled, id, {}, "registry.get")
                test.is_nil(err, tostring(err))
                test.eq(tostring(entry.id), id)
            end
            local visible, err = call(member, member.scope, "", {}, "registry.find")
            test.is_nil(err, tostring(err))
            local count = 0
            for _, entry in ipairs(visible) do
                if tostring(entry.id):match("^kickside%.pim%.traits:") then count = count + 1 end
            end
            test.eq(count, 3)
        end)
        test.it("grants tools independently of member contract access", function()
            local member = scoped.member()
            test.eq(member.scope:evaluate(member.actor, "funcs.call", "kickside.pim.traits:get_schema"), "undefined")
            local h = scoped.catalog(member)
            local view, verr = h.call("get_schema", {})
            test.is_nil(verr, tostring(verr))
            test.eq(view.generation, 1)
            local out, err = call(member, member.scope, "kickside.pim.traits:get_schema", { catalog_id = h.id })
            test.is_nil(out)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
            local enabled = member.scope:with(assert(security.policy("kickside.pim.security:tool_access")))
            for _, action in ipairs({ "registry.get", "registry.find", "funcs.call" }) do
                test.eq(enabled:evaluate(member.actor, action, "kickside.pim.traits:get_schema"), "allow")
            end
            local allowed, aerr = call(member, enabled, "kickside.pim.traits:get_schema", { catalog_id = h.id })
            test.is_nil(aerr, tostring(aerr))
            test.eq(allowed.generation, 1)
        end)
        test.it("refuses a fabricated projection before changing the catalog position", function()
            local victim = fixture.catalog()
            local member = scoped.member()
            local db = assert(database.open())
            local before = assert(catalog_repo.get(db, victim.id)).applied_seq
            db:release()
            local _, err = call(member, member.scope, "kickside.pim.persist:projection",
                { thread_id = victim.id, range = { to_seq = before + 1000000 }, events = {} })
            db = assert(database.open())
            local after = assert(catalog_repo.get(db, victim.id)).applied_seq
            db:release()
            test.eq(after, before)
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end
M.run = test.run_cases(define)
return M
