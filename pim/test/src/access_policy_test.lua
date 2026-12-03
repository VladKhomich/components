-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")
local security = require("security")
local funcs = require("funcs")
local http_client = require("http_client")
local gateway = require("gateway")

local SECURITY = "kickside.pim.security:"

local ENDPOINTS = {
    ["kickside.pim.api:configure_plugin.endpoint"] = true,
    ["kickside.pim.api:list.endpoint"] = true,
    ["kickside.pim.api:get_catalog.endpoint"] = true,
    ["kickside.pim.api:create.endpoint"] = true,
    ["kickside.pim.api:update.endpoint"] = true,
    ["kickside.pim.api:get_schema.endpoint"] = true,
    ["kickside.pim.api:plan_schema.endpoint"] = true,
    ["kickside.pim.api:apply_schema.endpoint"] = true,
    ["kickside.pim.api:get.endpoint"] = true,
    ["kickside.pim.api:query.endpoint"] = true,
    ["kickside.pim.api:list_history.endpoint"] = true,
    ["kickside.pim.api:apply.endpoint"] = true,
    ["kickside.pim.api:propose.endpoint"] = true,
    ["kickside.pim.api:decide.endpoint"] = true,
    ["kickside.pim.api:list_proposals.endpoint"] = true,
    ["kickside.pim.api:release.endpoint"] = true,
    ["kickside.pim.api:withdraw.endpoint"] = true,
    ["kickside.pim.api:rebuild.endpoint"] = true,
    ["kickside.pim.api:list_links.endpoint"] = true,
    ["kickside.pim.api:explain.endpoint"] = true,
    ["kickside.pim.api:list_changes.endpoint"] = true,
    ["kickside.pim.api:list_publications.endpoint"] = true,
    ["kickside.pim.api:get_release.endpoint"] = true,
    ["kickside.pim.api:get_model_release.endpoint"] = true,
    ["kickside.pim.api:list_releases.endpoint"] = true,
    ["kickside.pim.api:list_terms.endpoint"] = true,
    ["kickside.pim.api:schema_options.endpoint"] = true,
}

local function define()
    test.describe("module access", function()
        test.it("discovers only the catalog, traits, tools, blocks, and integration bindings and ports", function()
            local policy = assert(security.policy(SECURITY .. "module_access"))
            local actor = security.new_actor("discovery-probe", {})
            local found = 0
            for _, entry in ipairs(assert(registry.find({}))) do
                local id = tostring(entry.id)
                if id:match("^kickside%.pim[:.]") then
                    local discoverable = id == "kickside.pim:catalog" or id == "kickside.pim.binding:catalog_service"
                        or (id:match("^kickside%.pim%.traits:") and id ~= "kickside.pim.traits:pim_tool")
                        or (id:match("^kickside%.pim%.blocks:") and entry.kind == "registry.entry")
                        or id:match("^kickside%.pim%.events:.*_port$")
                        or (id:match("^kickside%.pim%.sink:") and
                            (entry.kind == "contract.binding" or id:match("_port$")))
                    if discoverable then found = found + 1 end
                    for _, action in ipairs({ "registry.get", "registry.find" }) do
                        test.eq(policy:evaluate(actor, action, id), discoverable and "allow" or "undefined", id)
                    end
                    test.eq(policy:evaluate(actor, "funcs.call", id), "undefined", id)
                end
            end
            test.eq(found, 62)
        end)

        test.it("dispatches the catalog contract without authorizing direct calls to its methods", function()
            local policy = assert(security.policy(SECURITY .. "module_runtime"))
            local catalog = assert(registry.get("kickside.pim:catalog"))
            local actor = security.new_actor("runtime-probe", {})
            test.eq(policy:evaluate(actor, "contract.get", "kickside.pim:catalog"), "allow")
            test.eq(policy:evaluate(actor, "contract.open", "kickside.pim.binding:catalog_service"), "allow")
            local binding = assert(registry.get("kickside.pim.binding:catalog_service"))
            local methods = binding.data.contracts[1].methods
            local count = 0
            for name, id in pairs(methods) do
                count = count + 1
                test.eq(policy:evaluate(actor, "contract.call", name), "allow", name)
                test.eq(policy:evaluate(actor, "funcs.call", id), "undefined", id)
            end
            test.eq(count, 32, tostring(catalog.id))
            for _, id in ipairs({ "kickside.pim.persist:catalog_repo", "kickside.pim.events:product.checked",
                "kickside.pim.api:apply.endpoint", "kickside.pim:family_check" }) do
                for _, action in ipairs({ "registry.get", "registry.find", "contract.get", "contract.call", "funcs.call" }) do
                    test.eq(policy:evaluate(actor, action, id), "undefined", id .. " " .. action)
                end
            end
        end)

        test.it("authorizes tool lookup through the public Agents contract", function()
            local policy = assert(security.policy(SECURITY .. "tools_catalog"))
            local actor = security.new_actor("tools-catalog-probe", {})
            test.eq(policy:evaluate(actor, "contract.get", "kickside.agents:tools"), "allow")
            test.eq(policy:evaluate(actor, "contract.open", "kickside.agents.registry:tools_registry"), "allow")
            test.eq(policy:evaluate(actor, "contract.call", "find"), "allow")
            test.eq(policy:evaluate(actor, "contract.call", "list"), "undefined")
            local handler = "kickside.agents.registry:t_find"
            test.eq(policy:evaluate(actor, "funcs.call", handler), "undefined")
            test.eq(policy:evaluate(actor, "registry.get", handler), "undefined")
            test.eq(policy:evaluate(actor, "contract.call", handler), "undefined")
        end)

        test.it("authorizes upload metadata through the public Content Provider contract", function()
            local policy = assert(security.policy(SECURITY .. "uploads_content"))
            local actor = security.new_actor("uploads-content-probe", {})
            test.eq(policy:evaluate(actor, "contract.get", "kickside.contract:content_provider"), "allow")
            test.eq(policy:evaluate(actor, "contract.open", "kickside.uploads:content_provider"), "allow")
            test.eq(policy:evaluate(actor, "contract.call", "get_info"), "allow")
            test.eq(policy:evaluate(actor, "contract.call", "get_content"), "undefined")
            local handler = "kickside.uploads.binding:get_info_func"
            test.eq(policy:evaluate(actor, "funcs.call", handler), "undefined")
            test.eq(policy:evaluate(actor, "registry.get", handler), "undefined")
            test.eq(policy:evaluate(actor, "contract.call", handler), "undefined")
        end)

        test.it("separates member job discovery from platform dispatch", function()
            local jobs = assert(security.policy(SECURITY .. "job_declarations"))
            local actor = security.new_actor("jobs-probe", {})
            for _, name in ipairs({ "rebuild", "term_merge", "release_model", "plugins", "plugins_reconcile", "checks" }) do
                local id = "kickside.pim.jobs:" .. name
                test.eq(jobs:evaluate(actor, "registry.get", id), "allow", id)
                test.eq(jobs:evaluate(actor, "funcs.call", id), "undefined", id)
            end
            for _, name in ipairs({ "plugins_batch", "import", "import_batch" }) do
                local id = "kickside.pim.jobs:" .. name
                test.eq(jobs:evaluate(actor, "registry.get", id), "undefined", id)
                test.eq(jobs:evaluate(actor, "funcs.call", id), "undefined", id)
            end
        end)

        test.it("denies private callbacks to an unrelated process", function()
            local process = assert(security.named_scope("wippy.security:process"))
                :without(assert(security.policy("wippy.security:general")))
            local actor = security.new_actor("unrelated-process", {})
            test.is_false(process:evaluate(actor, "funcs.call", "kickside.pim.jobs:owner") == "allow")
            local callbacks = {
                "kickside.pim.persist:projection", "kickside.pim.binding:projection_committed",
                "kickside.pim.binding:delete_func", "kickside.pim.migrations:01_catalog",
                "kickside.pim.jobs:plugins_boot", "kickside.pim.jobs:plugins_reconcile",
                "example.shelf.binding:stock_worker", "example.shelf.binding:delete", "example.shelf.migrations:01_shelf",
                "example.third.binding:sample_worker", "example.third.binding:feed_worker",
                "example.third.binding:delete", "example.third.migrations:01_inspection",
                "app.compliance:state_worker", "app.compliance:event_worker", "app.compliance:delete",
                "app:plugin_state_worker", "app:plugin_projection_worker",
            }
            for _, name in ipairs({ "rebuild", "term_merge", "release_model", "plugins", "checks", "import" }) do
                local id = "kickside.pim.jobs:" .. name
                callbacks[#callbacks + 1] = id
                callbacks[#callbacks + 1] = id .. "_batch"
            end
            local executor = funcs.new():with_actor(actor):with_scope(process)
            for _, id in ipairs(callbacks) do
                test.is_false(process:evaluate(actor, "funcs.call", id) == "allow", id)
                local result, err = executor:call("app:direct_call", { id = id })
                test.is_nil(result, id)
                test.eq(assert(err):kind(), errors.PERMISSION_DENIED, id)
            end
        end)

        test.it("declares event retention as an integer requirement", function()
            local retention = assert(registry.get("kickside.pim:catalog_event_retention_days"))
            test.eq(retention.meta.value_type, "integer")
        end)

        test.it("admits exactly the listed endpoint identities", function()
            local policy_id = SECURITY .. "member_endpoints"
            local declaration = assert(registry.get(policy_id))
            test.is_true(declaration.meta.private)
            test.eq(#declaration.data.policy.resources, 27)
            local listed = {}
            for _, id in ipairs(declaration.data.policy.resources) do
                listed[id] = true
                local entry = assert(registry.get(id))
                test.is_true(entry.kind == "http.endpoint" or ENDPOINTS[id] == nil, id)
            end
            for id in pairs(ENDPOINTS) do test.is_true(listed[id] == true, id) end
            local policy = assert(security.policy(policy_id))
            local actor = security.new_actor("pim-member", {})
            local endpoints = assert(registry.find({ [".kind"] = "http.endpoint" }))
            for _, entry in ipairs(endpoints) do
                local id = tostring(entry.id)
                if id:find("^kickside%.pim") then test.eq(policy:evaluate(actor, "access", id), ENDPOINTS[id] and "allow" or "undefined", id) end
            end
            test.eq(policy:evaluate(actor, "access", "kickside.pim.api:call.endpoint.unlisted"), "undefined")
        end)

        test.it("defaults the scope to platform Members and binds every host resource without defaults", function()
            local scope = assert(registry.get("kickside.pim.security:user_security_scope"))
            test.eq(scope.meta.value_kind, "security.scope")
            test.eq(scope.data.default, "kickside.security.groups:members")
            local bundle = assert(registry.get(SECURITY .. "module_access"))
            local expected_targets = { module_access = true }
            for _, name in ipairs({ "module_runtime", "job_declarations", "member_endpoints", "component_runtime",
                "integration_runtime", "block_runtime", "port_schemas" }) do
                expected_targets[name] = true
            end
            test.eq(#bundle.meta.includes, 7)
            for _, id in ipairs(bundle.meta.includes) do
                test.is_true(expected_targets[id:match("^kickside%.pim%.security:(.+)$")], id)
                test.is_true(assert(registry.get(id)).meta.private, id)
            end
            for _, target in ipairs(scope.data.targets) do
                local name = target.entry:match("^kickside%.pim%.security:(.+)$")
                test.is_true(expected_targets[name], target.entry)
                test.eq(target.path, ".groups +=")
                expected_targets[name] = nil
            end
            test.is_nil(next(expected_targets))
            local expected = { ["kickside.pim:api_router"] = "http.router", ["kickside.pim:target_db"] = "db.sql" }
            for id, kind in pairs(expected) do
                local requirement = assert(registry.get(id))
                test.eq(requirement.meta.value_kind, kind, id)
                test.is_nil(requirement.data.default, id)
            end
        end)

        test.it("authorizes the exact Component, integration, and Block dispatch targets", function()
            local component = assert(security.policy(SECURITY .. "component_runtime"))
            local integration = assert(security.policy(SECURITY .. "integration_runtime"))
            local blocks = assert(security.policy(SECURITY .. "block_runtime"))
            local actor = security.new_actor("transport-probe", {})
            test.eq(component:evaluate(actor, "registry.get", "kickside.pim.binding:catalog"), "allow")
            test.eq(component:evaluate(actor, "contract.open", "kickside.pim.binding:catalog"), "allow")
            test.eq(component:evaluate(actor, "registry.find", "kickside.pim.binding:ui_app_key"), "allow")
            test.eq(component:evaluate(actor, "funcs.call", "kickside.pim.binding:authorize_ui_app"), "undefined")
            test.eq(component:evaluate(actor, "funcs.call", "kickside.pim.binding:delete_func"), "undefined")
            for _, name in ipairs({ "products", "publications", "products_feed", "proposals" }) do
                test.eq(integration:evaluate(actor, "contract.open", "kickside.pim.sink:" .. name), "allow")
            end
            test.eq(integration:evaluate(actor, "funcs.call", "kickside.pim.sink:write"), "undefined")
            for _, name in ipairs({ "get_product", "query_products", "apply", "release", "wait_for_product" }) do
                test.eq(blocks:evaluate(actor, "funcs.call", "kickside.pim.blocks:" .. name .. ".run"), "allow")
            end
            test.eq(blocks:evaluate(actor, "funcs.call", "kickside.pim.binding:apply"), "undefined")
        end)

        test.it("lets Automation read exactly the event schemas backing its ports", function()
            local id = SECURITY .. "port_schemas"
            local policy = assert(security.policy(id))
            local actor = security.new_actor("port-schema-probe", {})
            local ports = assert(registry.find({ ["meta.type"] = "kickside.automation.port" }))
            local port_events = {}
            for _, port in ipairs(ports) do
                if tostring(port.id):match("^kickside%.pim%.events:") then
                    port_events[port.data.event] = true
                end
            end
            local resources = assert(registry.get(id)).data.policy.resources
            test.eq(#resources, 15)
            for _, event in ipairs(resources) do
                test.is_true(port_events[event] == true, event)
                port_events[event] = nil
                test.eq(policy:evaluate(actor, "registry.get", event), "allow", event)
                test.eq(policy:evaluate(actor, "threads.output.publish", event), "undefined", event)
            end
            test.is_nil(next(port_events))
            for _, name in ipairs({ "product.checked", "asset.reserved", "assets.reaping", "rebuild.completed" }) do
                test.eq(policy:evaluate(actor, "registry.get", "kickside.pim.events:" .. name), "undefined")
            end
        end)

        test.it("binds retention database access to the exact configured database", function()
            local policy = assert(security.policy("kickside.pim.security:retention_db_access"))
            local actor = security.new_actor("retention-probe", {})
            test.eq(policy:evaluate(actor, "db.get", "app:db"), "allow")
            test.eq(policy:evaluate(actor, "db.get", "app:other_database"), "undefined")
        end)

        test.it("reserves every catalog event for the producer that appends it", function()
            local binding = assert(registry.get("kickside.pim.binding:catalog"))
            local holders: { [string]: integer } = {}
            local members = assert(security.named_scope("kickside.security.groups:members"))
            for _, name in ipairs({ "schema_output_publish", "item_output_publish", "release_output_publish",
                "withdraw_output_publish", "purge_output_publish", "asset_reserve_publish", "proposal_submit_publish", "proposal_decide_publish", "checks_output_publish",
                "rebuild_output_publish" }) do
                local id = "kickside.pim.security:" .. name
                local entry = assert(registry.get(id))
                test.is_true(entry.meta.private == true, name)
                test.is_true(entry.meta.service_only == true, name)
                test.is_nil(entry.data.groups, name)
                test.is_false(members:contains(id), name)
                test.eq(table.concat(entry.data.policy.actions, ","), "registry.get,threads.output.publish", name)
                local resources = entry.data.policy.resources
                if type(resources) == "string" then resources = { resources } end
                for _, event in ipairs(resources) do holders[event] = (holders[event] or 0) + 1 end
            end
            local declared = binding.meta.events.output
            test.eq(#declared, 19)
            test.eq(#binding.meta.events.input, 0)
            local member = security.new_actor("pim-member", {})
            for _, shape in ipairs(declared) do
                test.is_true(shape.system_only == true, shape.type)
                test.eq(holders[shape.type], 1, shape.type)
                test.is_false(members:evaluate(member, "threads.output.publish", shape.type) == "allow", shape.type)
            end
        end)

        test.it("refuses unauthenticated HTTP calls on every endpoint", function()
            local base = gateway.url("/api/pim/catalogs")
            local cases = { { "GET", base }, { "POST", base }, { "POST", base .. "/00000000-0000-0000-0000-000000000000/query" } }
            for _, c in ipairs(cases) do
                local res, err = http_client.request(c[1], c[2], { body = "{}", headers = { ["Content-Type"] = "application/json" } })
                test.is_nil(err, c[2])
                test.eq(res.status_code, 401, c[1] .. " " .. c[2])
            end
        end)
    end)
end

return { run = test.run_cases(define) }
