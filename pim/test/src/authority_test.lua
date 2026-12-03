-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local funcs = require("funcs")
local database = require("database")
local security = require("security")
local registry = require("registry")
local values = require("values")
local M = {}
local callbacks = {
    "kickside.pim.persist:projection", "kickside.pim.binding:projection_committed",
    "kickside.pim.jobs:plugins_batch",
    "kickside.pim.jobs:rebuild",
    "kickside.pim.jobs:term_merge", "kickside.pim.jobs:release_model",
    "kickside.pim.binding:delete_func", "kickside.pim.migrations:01_catalog", "kickside.pim.jobs:rebuild_batch", "kickside.pim.jobs:checks", "kickside.pim.jobs:checks_batch", "kickside.pim.jobs:term_merge_batch", "kickside.pim.jobs:release_model_batch",
}
local function call(member: scoped.Session, scope: security.Scope, id: string, input: unknown, action: string?): (unknown, error?)
    local caller = assert(security.policy("app:caller_only"))
    return funcs.new():with_actor(member.actor):with_scope(scope:with(caller)):call("app:direct_call", { id = id, input = input, action = action })
end
local function define()
    test.describe("platform callback authority", function()
        test.it("runs catalog fixtures with member access and denies direct dispatch", function()
            local owner = fixture.catalog()
            local catalog, err = owner.call("get_catalog", {})
            test.is_nil(err, tostring(err))
            test.eq(catalog.catalog_id, owner.id)
            local member = scoped.member()
            test.is_false(member.scope:evaluate(member.actor, "funcs.call", "kickside.pim.jobs:owner") == "allow")
            local result, denied = owner.executor:call("app:direct_call", {
                id = "kickside.pim.binding:get_catalog", input = { catalog_id = owner.id },
            })
            test.is_nil(result)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
        end)

        test.it("limits private PIM grants to the shipped retention scope", function()
            local owner = assert(registry.get("kickside.pim.jobs:owner")).data.security
            local sweep = assert(registry.get("app:retention_pass")).data.security
            test.eq(table.concat(sweep.policies, ","), table.concat(owner.policies, ","))
            test.is_nil(sweep.groups)
            local private = { ["app:user"] = true }
            for _, entry in ipairs(assert(registry.find({ [".kind"] = "security.policy" }))) do
                local id = tostring(entry.id)
                if id:match("^kickside%.pim%.security:") and entry.meta.private then private[id] = true end
            end
            for _, entry in ipairs(assert(registry.find({ [".kind"] = "function.lua" }))) do
                local id = tostring(entry.id)
                if id ~= "app:retention_pass" and (id:match("^app[:.]") or id:match("^example%.")) then
                    local frame = entry.data.security or {}
                    for _, policy in ipairs(frame.policies or {}) do
                        test.is_nil(private[policy], id .. " uses " .. policy)
                    end
                end
            end
        end)

        test.it("declares plugin authority on the binding and job frames that need it", function()
            local frames = {
                binding = { "create", "plan_schema", "apply_schema", "configure_plugin", "update", "apply",
                    "propose", "decide", "release", "query", "explain", "get_schema", "schema_options",
                    "plugin_context", "plugin_feed", "import_into", "trait_build", "trait_build_reads",
                    "adopt_asset", "rebuild", "withdraw" },
                jobs = { "plugins_batch", "plugins_reconcile", "checks_batch", "term_merge_batch",
                    "release_model_batch" },
            }
            for namespace, names in pairs(frames) do
                for _, name in ipairs(names) do
                    local id = "kickside.pim." .. namespace .. ":" .. name
                    local frame = assert(registry.get(id)).data.security
                    local groups, policies = {}, {}
                    for _, group in ipairs(frame.groups or {}) do groups[group] = true end
                    for _, policy in ipairs(frame.policies or {}) do policies[policy] = true end
                    test.is_true(groups["kickside.pim.security:plugins"] == true, id)
                    test.is_true(policies["kickside.pim.security:plugin_calls"] == true, id)
                end
            end
            local plain = assert(registry.get("kickside.pim.binding:list_history")).data.security
            test.is_nil(plain.groups)
        end)

        test.it("lets deferred term merges validate tool descriptions during the plugin check", function()
            local frame = assert(registry.get("kickside.pim.jobs:term_merge_batch")).data.security
            local can_find_tools = false
            for _, id in ipairs(frame.policies) do
                if id == "kickside.pim.security:tools_catalog" then can_find_tools = true end
            end
            test.is_true(can_find_tools)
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
        for _, id in ipairs({ "kickside.pim.jobs:import", "kickside.pim.jobs:import_batch" }) do
            test.it("has no dispatch entry for " .. id, function()
                test.is_nil((registry.get(id)))
                local member = scoped.member()
                test.is_true(member.scope:evaluate(member.actor, "funcs.call", id) ~= "allow")
            end)
        end
        test.it("reserves direct catalog metadata publication for its callers", function()
            local member = scoped.member()
            local id = "kickside.pim.binding:publish_meta"
            test.eq(member.scope:evaluate(member.actor, "funcs.call", id), "undefined")
            local result, err = call(member, member.scope, id, {})
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
            local policy = assert(registry.get("kickside.pim.security:publish_meta_call"))
            test.is_true(policy.meta.service_only)
            test.eq(#policy.data.policy.resources, 1)
            test.eq(policy.data.policy.resources[1], id)
            test.eq(#policy.data.policy.actions, 1)
            test.eq(policy.data.policy.actions[1], "funcs.call")
            for _, name in ipairs({ "propose", "decide" }) do
                local entry = assert(registry.get("kickside.pim.binding:" .. name))
                for _, grant in ipairs(entry.data.security.policies) do
                    test.is_true(grant ~= "kickside.pim.security:publish_meta_call")
                end
            end
        end)
        test.it("protects catalog state from unauthorized or malformed plugin configuration", function()
            local owner, stranger = scoped.member(), scoped.member()
            local h = scoped.catalog(owner)
            local before = assert(h.call("get_catalog", {}))
            local request = { plugin = "app:state_plugin", config = {} }
            local denied, auth_err = stranger.call("configure_plugin", request, h.id)
            test.is_nil(denied)
            test.eq(assert(auth_err):kind(), errors.PERMISSION_DENIED)
            local malformed, shape_err = h.call("configure_plugin", { plugin = request.plugin, product_count = 999 })
            test.is_nil(malformed)
            test.eq(assert(shape_err):kind(), errors.INVALID)
            test.eq(values.canonical(assert(h.call("get_catalog", {}))), values.canonical(before))
        end)
        test.it("requires tool access to invoke discoverable traits and their builders", function()
            local member = scoped.member()
            local enabled = scoped.member(true)
            for _, id in ipairs({ "kickside.pim.traits:pim_readonly", "kickside.pim.traits:pim_trait", "kickside.pim.traits:pim_admin", "kickside.pim.binding:trait_build", "kickside.pim.binding:trait_build_reads" }) do
                for _, action in ipairs({ "registry.get", "registry.find", "funcs.call" }) do
                    local discovery = action ~= "funcs.call" and id:match("^kickside%.pim%.traits:")
                    test.eq(member.scope:evaluate(member.actor, action, id), discovery and "allow" or "undefined", id .. " " .. action)
                    test.eq(enabled.scope:evaluate(enabled.actor, action, id), "allow")
                end
                local entry, err = call(enabled, enabled.scope, id, {}, "registry.get")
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
            local enabled = scoped.member(true)
            assert(h.call("grant", { subject_id = enabled.id, mask = 1 }))
            for _, action in ipairs({ "registry.get", "registry.find", "funcs.call" }) do
                test.eq(enabled.scope:evaluate(enabled.actor, action, "kickside.pim.traits:get_schema"), "allow")
            end
            local allowed, aerr = call(enabled, enabled.scope, "kickside.pim.traits:get_schema", { catalog_id = h.id })
            test.is_nil(aerr, tostring(aerr))
            test.eq(allowed.generation, 1)
        end)
        test.it("refuses a fabricated projection before changing the catalog position", function()
            local victim = fixture.catalog()
            local member = scoped.member()
            local db = assert(database.open())
            local before = assert(database.catalog(db, victim.id)).applied_seq
            db:release()
            local _, err = call(member, member.scope, "kickside.pim.persist:projection",
                { thread_id = victim.id, range = { to_seq = before + 1000000 }, events = {} })
            db = assert(database.open())
            local after = assert(database.catalog(db, victim.id)).applied_seq
            db:release()
            test.eq(after, before)
            test.not_nil(err)
            test.eq(err:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end
M.run = test.run_cases(define)
return M
