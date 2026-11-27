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
        test.it("runs catalog fixtures with member access and denies direct dispatch", function()
            local owner = fixture.catalog()
            local catalog, err = owner.call("get_catalog", {})
            test.is_nil(err, tostring(err))
            test.eq(catalog.catalog_id, owner.id)
            local result, denied = owner.executor:call("app:direct_call", {
                id = "kickside.pim.binding:get_catalog", input = { catalog_id = owner.id },
            })
            test.is_nil(result)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
        end)

        test.it("keeps wildcard and private PIM policies off harness frames", function()
            local private = { ["app:user"] = true }
            for _, entry in ipairs(assert(registry.find({ [".kind"] = "security.policy" }))) do
                local id = tostring(entry.id)
                if id:match("^kickside%.pim%.security:") and entry.meta.private then private[id] = true end
            end
            for _, entry in ipairs(assert(registry.find({ [".kind"] = "function.lua" }))) do
                local id = tostring(entry.id)
                if id:match("^app[:.]") or id:match("^example%.") then
                    local frame = entry.data.security or {}
                    for _, policy in ipairs(frame.policies or {}) do
                        test.is_nil(private[policy], id .. " uses " .. policy)
                    end
                end
            end
        end)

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
