-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http_client = require("http_client")
local json = require("json")
local registry = require("registry")
local security = require("security")
local fixtures = require("fixtures")
local fixture = require("fixture")
local gateway = require("gateway")
local schemas = require("schemas")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")
local canonical = require("canonical")

local TRAITS = "kickside.work.planning.traits:"
local PLANNING = "kickside.work.planning:"
local SECURITY = "kickside.work.planning.security:"

local METHODS = {
    plan_sprint = "WorkPlanSprint",
    move_dates = "WorkMovePlanningDates",
    check_capacity = "WorkCheckSprintCapacity",
    set_capacity = "WorkSetSprintCapacity",
    workload = "WorkReadWorkload",
    roadmap = "WorkReadRoadmap",
    plan_close = "WorkPlanCloseSprint",
    close = "WorkCloseSprint",
}

local ENDPOINTS = {
    plan_sprint = "kickside.work.planning.api:plan_sprint.endpoint",
    move_dates = "kickside.work.planning.api:move_dates.endpoint",
    check_capacity = "kickside.work.planning.api:check_capacity.endpoint",
    set_capacity = "kickside.work.planning.api:set_capacity.endpoint",
    workload = "kickside.work.planning.api:workload.endpoint",
    roadmap = "kickside.work.planning.api:roadmap.endpoint",
    plan_close = "kickside.work.planning.api:plan_close.endpoint",
    close = "kickside.work.planning.api:close.endpoint",
}

local PLANNING_ENDPOINTS = {}
for method in pairs(METHODS) do PLANNING_ENDPOINTS[ENDPOINTS[method]] = true end

local function exact(policy_id: string, expected: { [string]: boolean })
    local declaration = assert(registry.get(policy_id))
    local listed = {}
    for _, id in ipairs(declaration.data.policy.resources) do
        listed[id] = true
        test.eq(assert(registry.get(id)).kind, "http.endpoint", id)
        test.is_true(expected[id] == true, id)
    end
    for id in pairs(expected) do test.is_true(listed[id] == true, id) end
    local policy = assert(security.policy(policy_id))
    local actor = security.new_actor("work-member", {})
    local endpoints = assert(registry.find({ [".kind"] = "http.endpoint" }))
    local seen = 0
    for _, entry in ipairs(endpoints) do
        local id = tostring(entry.id)
        if id:find("^kickside%.work%.planning%.api:") then
            seen = seen + 1
            test.eq(policy:evaluate(actor, "access", id), expected[id] and "allow" or "undefined", id)
        end
    end
    test.eq(seen, 8)
    test.eq(policy:evaluate(actor, "access", "kickside.work.planning.api:unlisted.endpoint"), "undefined")
end

return { run = test.run_cases(function()
    test.describe("Generated Planning transports", function()
        test.it("declares Planning configuration and mounts its endpoints on the harness router", function()
            local expected = {
                ["kickside.work.planning:target_db"] = true,
                [PLANNING .. "encryption_key"] = true,
                ["kickside.work.planning.security:user_security_scope"] = true,
                [PLANNING .. "api_router"] = true,
                [PLANNING .. "ui_server"] = true,
            }
            local literal_types = { boolean = true, number = true, integer = true, string = true, object = true, array = true }
            for _, requirement in ipairs(assert(registry.find({ [".kind"] = "ns.requirement" }))) do
                local id = tostring(requirement.id)
                if id:match("^kickside%.work%.planning[.:]") then
                    test.is_true(expected[id] == true, id)
                    test.is_nil(literal_types[(requirement.meta or {}).value_kind], id .. " must declare literal types under meta.value_type")
                    expected[id] = nil
                end
            end
            test.is_nil(next(expected))
            local planning_router = assert(registry.get(PLANNING .. "api_router"))
            local planning_targets = {}
            for _, target in ipairs(planning_router.data.targets) do planning_targets[target.entry] = target.path end
            for id in pairs(PLANNING_ENDPOINTS) do
                test.eq(planning_targets[id], ".meta.router", id)
                test.eq(assert(registry.get(id)).meta.router, "app:api", id)
            end
            test.eq(#planning_router.data.targets, 8)
            test.eq(assert(registry.get(PLANNING .. "ui_static")).meta.server, "app:gateway")
        end)

        test.it("admits members to the declared Planning and sprint endpoints", function()
            exact("kickside.work.planning.security:member_endpoints", PLANNING_ENDPOINTS)
        end)

        test.it("offers a separate public policy for the exact Planning tools", function()
            local id = SECURITY .. "tool_access"
            local policy = assert(registry.get(id))
            test.eq(policy.kind, "security.policy")
            test.eq(policy.meta.title, "Work Planning tools")
            test.eq(policy.meta.surface, "kickside.work.planning")
            test.eq(policy.meta.intent, "tool_access")
            test.is_nil(policy.meta.private)
            test.eq(#(policy.data.groups or {}), 0)
            for _, included in ipairs(assert(registry.get(SECURITY .. "module_access")).meta.includes) do
                test.neq(included, id)
            end
            for _, target in ipairs(assert(registry.get(SECURITY .. "user_security_scope")).data.targets) do
                test.neq(target.entry, id)
            end
            local expected = {}
            for method in pairs(METHODS) do expected[TRAITS .. method] = true end
            for _, resource in ipairs(policy.data.policy.resources) do
                test.is_true(expected[resource] == true, resource)
                expected[resource] = nil
            end
            test.is_nil(next(expected))
        end)

        test.it("requires a tool grant while members retain Planning HTTP and panel access", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, PLANNING .. "pack")
            steps.ready(h)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            for method in pairs(METHODS) do
                local id = TRAITS .. method
                test.eq(member.scope:evaluate(member.actor, "registry.get", id), "undefined", id)
                test.eq(member.scope:evaluate(member.actor, "registry.find", id), "undefined", id)
                local output, err = member.call("tool." .. method, { board_id = h.id })
                test.is_nil(output, id)
                test.eq(assert(err):kind(), errors.PERMISSION_DENIED, id)
            end
            local reply = member.http("POST", "/api/work/planning/roadmap", { board_id = h.id })
            test.eq(reply.status, 200, reply.raw)
            local schema = member.http("POST", member.route(h.id, "get_schema"), { include_extensions = true })
            test.eq(schema.status, 200, schema.raw)
            local panels = {}
            for _, panel in ipairs(schema.body.data.extensions or {}) do panels[panel.id] = true end
            test.is_true(panels[PLANNING .. "sprints_panel"])
        end)

        test.it("requires authentication and maps invalid requests on all eight endpoints", function()
            local outsider, member = scoped.outsider(), scoped.member()
            for id in pairs(PLANNING_ENDPOINTS) do
                local endpoint = assert(registry.get(id)).data
                local path = "/api" .. endpoint.path
                local response, err = http_client.request(endpoint.method, gateway.url(path), {
                    body = "{}", headers = { ["Content-Type"] = "application/json" },
                })
                test.is_nil(err, path)
                test.eq(response.status_code, 401, path)
                test.eq(outsider.http(endpoint.method, path).status, 403, path)
                local malformed = member.http_raw(endpoint.method, path, "{")
                test.eq(malformed.status, 400, path)
                test.eq(malformed.body.kind, errors.INVALID, path)
                test.eq(malformed.body.details.code, "invalid_json", path)
                local invalid = member.http_raw(endpoint.method, path, "[]")
                test.eq(invalid.status, 400, path)
                test.eq(invalid.body.kind, errors.INVALID, path)
                test.eq(invalid.body.details.code, "invalid_shape", path)
            end
        end)

        test.it("keeps contract inputs and outputs in sync with the same HTTP and tool vocabulary", function()
            for _, id in ipairs({ "planning", "sprints", "sprint_reference" }) do
                local definition = assert(registry.get(PLANNING .. id))
                for _, method in ipairs(definition.data.methods) do
                    local input = assert(json.decode(method.input_schemas[1].definition))
                    local output = assert(json.decode(method.output_schemas[1].definition))
                    if id ~= "sprints" then
                        test.eq(canonical.encode(input), canonical.encode(schemas[method.name].input))
                        test.eq(canonical.encode(output), canonical.encode(schemas[method.name].output))
                    end
                    if id ~= "sprint_reference" then
                        local tool = assert(registry.get(TRAITS .. method.name))
                        test.eq(tool.meta.llm_alias, METHODS[method.name])
                        test.eq(canonical.encode(assert(json.decode(tool.meta.input_schema))), canonical.encode(input))
                        local endpoint = assert(registry.get(ENDPOINTS[method.name]))
                        test.eq(endpoint.data.method, "POST")
                        local prefix = id == "sprints" and "/work/sprints/" or "/work/planning/"
                        test.eq(endpoint.data.path, prefix .. method.name)
                    end
                end
            end
            for method, examples in pairs(fixtures) do
                for _, input in ipairs(examples.valid) do test.is_true(json.validate(schemas[method].input, input) == true) end
                for _, input in ipairs(examples.invalid) do test.is_false(json.validate(schemas[method].input, input) == true) end
            end
        end)

        test.it("runs the tool under the caller and emits the same validation and receipt as HTTP", function()
            local admin, writer, reader = scoped.admin(), scoped.member(true), scoped.member(true)
            local h = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, PLANNING .. "pack")
            steps.ready(h)
            assert(h.call("grant", { subject_id = writer.id, mask = 3 }))
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local item = steps.create(h, "issue", { title = "Move" })
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local payload = { board_id = h.id, sprint_id = sprint, key = "plan",
                changes = { { item = item, expected_version = 1, sprint_id = sprint } } }
            local denied, denied_err = reader.call("tool.plan_sprint", payload)
            test.is_nil(denied)
            assert(denied_err)
            test.eq(denied_err:kind(), errors.PERMISSION_DENIED)
            local planned, err = writer.call("tool.plan_sprint", payload)
            assert(planned, steps.detail(err))
            test.is_true(planned.success)
            test.is_true(planned.applied)
            local tool = assert(registry.get(TRAITS .. "plan_sprint"))
            test.is_true(json.validate(assert(json.decode(tool.meta.output_schema)), planned) == true)

            local route = "/api/work/planning/plan_sprint"
            local reply = writer.http("POST", route, payload)
            test.eq(reply.status, 200, reply.raw)
            test.is_true(reply.body.data.replayed)
            test.eq(reply.body.data.seq, planned.seq)
            payload.capacity = { unit = "minutes" }
            local _, tool_err = writer.call("tool.plan_sprint", payload)
            assert(tool_err)
            test.eq(tool_err:kind(), errors.INVALID)
            test.eq(writer.http("POST", route, payload).status, 400)
        end)
    end)
end) }
