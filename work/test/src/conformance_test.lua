-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local security = require("security")
local funcs = require("funcs")
local scoped = require("scoped")
local steps = require("steps")

local function define()
    test.describe("module declarations", function()
        test.it("boots Work without loading the Planning plugin", function()
            local planning = assert(registry.find({ [".id"] = "kickside.work.planning:plugin" }))
            test.eq(#planning, 0)
        end)

        test.it("validates requests independently through the installed board contract", function()
            local h = scoped.board(scoped.admin())
            local _, invalid = h.call("query", { limit = "many" })
            test.eq(assert(invalid):kind(), errors.INVALID)
            test.eq(invalid:details().code, "invalid_shape")
            local item = steps.create(h, "task", { title = "Valid request" })
            local page = steps.call(h, "query", { limit = 1 })
            test.eq(page.items[1].id, item)
            local _, apply_err = h.call("apply", { ops = "create" })
            test.eq(assert(apply_err):kind(), errors.INVALID)
            test.eq(apply_err:details().code, "invalid_shape")
            test.eq(steps.call(h, "count", {}).total, 1)
        end)

        test.it("reads committed snapshots without projection dispatch authority", function()
            local h = scoped.board(scoped.admin())
            local id = steps.create(h, "task", { title = "Committed" })
            local member = scoped.member()
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local page = assert(member.call("query", {}, h.id))
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, id)
            test.eq(page.items[1].values.title, "Committed")
        end)

        test.it("uses the bootloader startup barrier before cases execute", function()
            local service = assert(registry.get("wippy.bootloader:bootloader.service"))
            test.eq(service.data.lifecycle.startup, "complete")
            local waiters = assert(registry.find({ [".id"] = "app:wait_for_boot", ["meta.type"] = "test" }))
            test.eq(#waiters, 0)
        end)

        test.it("publishes named handlers with an exact router target per endpoint", function()
            local expected = { "list_packs", "pack_plan", "pack_apply", "create", "update", "list", "get_schema", "plan_schema", "apply_schema", "resume_migration",
                "apply", "approve", "report", "get", "query", "count", "list_changes", "list_history", "get_time_in_state", "list_links", "list_comments", "list_stage_runs", "explain", "configure_plugin", "bulk", "bulk_status", "cancel_bulk", "plan_move", "move", "move_status" }
            local definition = assert(registry.get("kickside.work:board"))
            local methods = {}
            for _, method in ipairs(definition.data.methods) do methods[method.name] = true end
            local router = assert(registry.get("kickside.work:api_router"))
            local routed = {}
            for _, target in ipairs(router.data.targets) do
                local endpoint = registry.get(target.entry)
                if endpoint and endpoint.kind == "http.endpoint" then
                    test.eq(target.path, ".meta.router", target.entry)
                    routed[endpoint.data.func] = endpoint
                end
            end
            local function handler_of(endpoint)
                return assert(registry.get(tostring(endpoint.id):match("^[^:]+") .. ":" .. endpoint.data.func))
            end
            local shared_source = handler_of(assert(routed.list_packs, "list_packs endpoint")).data.source
            test.not_nil(shared_source)
            for _, method in ipairs(expected) do
                test.is_true(methods[method] == true, method)
                local endpoint = assert(routed[method], method)
                local handler = handler_of(endpoint)
                test.eq(endpoint.kind, "http.endpoint", method)
                test.eq(tostring(endpoint.id), tostring(handler.id) .. ".endpoint", method)
                test.eq(handler.kind, "function.lua", method)
                test.eq(handler.data.method, method, method)
                test.eq(handler.data.source, shared_source, method)
            end
            test.is_true(methods.schema_options == true)
            test.eq(assert(registry.get("kickside.work.traits:schema_options")).data.method, "schema_options")
            test.is_true(methods.plugin_context == true)
            test.eq(#assert(registry.find({ [".id"] = "kickside.work.traits:plugin_context" })), 0, "host admission adds no tool")
            test.is_true(methods.plugin_feed == true)
            test.eq(#assert(registry.find({ [".id"] = "kickside.work.extensions:plugin_feed" })), 0)
            test.is_true(methods.delete == true, "board teardown contract")
            test.eq(#definition.data.methods, #expected + 4)
            test.eq(assert(registry.get("kickside.work:types")).kind, "library.lua")
        end)

        test.it("grants deferred identity resolution to each exact worker", function()
            local actor = security.new_actor("worker-probe", {})
            for _, name in ipairs({ "migrate", "rebalance", "recompute", "reindex", "process", "advance" }) do
                local id = "kickside.work.jobs:" .. name
                local worker = assert(registry.get(id))
                local allowed = false
                for _, policy_id in ipairs(worker.data.security and worker.data.security.policies or {}) do
                    local policy = assert(security.policy(policy_id))
                    if policy:evaluate(actor, "kickside.execution.defer", id) == "allow" then allowed = true end
                    test.eq(policy:evaluate(actor, "kickside.execution.defer", id .. "_batch"), "undefined", id)
                end
                test.is_true(allowed, id)
            end
        end)

        test.it("keeps product configuration in component declarations", function()
            local requirements = assert(registry.find({ [".kind"] = "ns.requirement" }))
            local literal_types = { boolean = true, number = true, integer = true, string = true, object = true, array = true }
            local expected = { ["kickside.work:target_db"] = true, ["kickside.work:api_router"] = true,
                ["kickside.work:registry_admin_grant"] = true, ["kickside.work:board_event_retention_days"] = true,
                ["kickside.work.security:user_security_scope"] = true,
                ["kickside.work.agent_queue.security:user_security_scope"] = true }
            for _, entry in ipairs(requirements) do
                if tostring(entry.id):match("^kickside%.work[.:]") then
                    test.is_true(expected[tostring(entry.id)] == true, tostring(entry.id))
                    test.is_nil(literal_types[(entry.meta or {}).value_kind], tostring(entry.id) .. " must declare literal types under meta.value_type")
                end
            end
            local router = assert(registry.get("kickside.work:api_router"))
            for _, target in ipairs(router.data.targets) do
                test.is_nil(tostring(target.entry):match("^kickside%.work%.api%.sprints:"), target.entry)
            end
            for _, method in ipairs({ "plan_close", "close" }) do
                local endpoint = registry.get("kickside.work.api.sprints:" .. method .. ".endpoint")
                test.is_nil(endpoint)
            end
            local binding = assert(registry.find({ [".kind"] = "contract.binding", ["meta.thread_class"] = "work.board" }))[1]
            test.is_nil(binding.meta.component)
            test.eq(binding.meta.retention.event_days, 17)
            local requirement = assert(registry.get("kickside.work:board_event_retention_days"))
            test.eq(requirement.data.default, 90)
            test.eq(requirement.meta.value_type, "integer")
            test.eq(assert(registry.get("kickside.work:registry_admin_grant")).meta.value_type, "object")
            local delete_func = nil
            for _, c in ipairs(binding.data.contracts) do
                if c.contract == "kickside.contract:deletable" then delete_func = c.methods.delete end
            end
            test.eq(assert(registry.get(assert(delete_func))).data.method, "handle")
        end)
    end)
end
return { run = test.run_cases(define) }
