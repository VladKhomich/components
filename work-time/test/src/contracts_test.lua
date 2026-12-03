-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local json = require("json")
local registry = require("registry")
local contract = require("contract")
local time = require("time")
local scoped = require("scoped")
local steps = require("steps")
local schemas = require("schemas")
local canonical_json = require("canonical_json")
local fixtures = require("fixtures")
local test = require("test")

local PLUGIN = "kickside.work.time:plugin"
local TRAITS = "kickside.work.time.traits:"
local SECURITY = "kickside.work.time.security:"

local M = {}

M.run = test.run_cases(function()
    test.describe("Generated Work Time transports", function()
        test.it("mounts the eight Time endpoints through the root router and grants their exact IDs", function()
            local router = assert(registry.get("kickside.work.time:api_router"))
            local access = assert(registry.get("kickside.work.time.security:member_endpoints"))
            local resources = {}
            for _, id in ipairs(access.data.policy.resources) do resources[id] = true end
            local targets = {}
            for _, target in ipairs(router.data.targets) do
                test.eq(target.path, ".meta.router")
                test.eq(assert(registry.get(target.entry)).meta.router, "app:api")
                test.is_true(resources[target.entry] == true, target.entry)
                targets[target.entry] = true
                resources[target.entry] = nil
            end
            test.is_nil(next(resources))
            for _, endpoint in ipairs({
                "kickside.work.time.api:create.endpoint",
                "kickside.work.time.api:edit.endpoint",
                "kickside.work.time.api:delete.endpoint",
                "kickside.work.time.api:list.endpoint",
                "kickside.work.time.api:totals.endpoint",
                "kickside.work.time.api:summary.endpoint",
                "kickside.work.time.api:export.endpoint",
                "kickside.work.time.api:context.endpoint",
            }) do
                test.is_true(targets[endpoint] == true, endpoint)
            end
            test.eq(#router.data.targets, 8)
        end)

        test.it("keeps contract, HTTP and tool schemas aligned and declares exact MCP scopes", function()
            local definition = assert(registry.get("kickside.work.time:time"))
            for _, method in ipairs(definition.data.methods) do
                local input = assert(json.decode(method.input_schemas[1].definition))
                local output = assert(json.decode(method.output_schemas[1].definition))
                test.eq(assert(canonical_json.encode(input)), assert(canonical_json.encode(schemas[method.name].input)))
                test.eq(assert(canonical_json.encode(output)), assert(canonical_json.encode(schemas[method.name].output)))
            end
            local aliases = {
                log_time = { "create", "WorkLogTime", "state.write" },
                edit_worklog = { "edit", "WorkEditWorklog", "state.write" },
                delete_worklog = { "delete", "WorkDeleteWorklog", "state.write" },
                list_worklogs = { "list", "WorkListWorklogs", "state.read" },
                time_totals = { "totals", "WorkTimeTotals", "state.read" },
            }
            local definition = assert(contract.get("kickside.work:plugin"))
            local binding = assert(definition:open(PLUGIN))
            local plugin = assert(binding:describe(table.create(0, 1)))
            test.eq(#plugin.capabilities.tools, 5)
            for _, tool in ipairs(plugin.capabilities.tools) do
                local id = tool.id
                local entry = assert(registry.get(id))
                local spec = assert(aliases[entry.name or id:match(":(.*)$")])
                test.eq(id, TRAITS .. id:match(":(.*)$"))
                test.eq(entry.meta.llm_alias, spec[2])
                test.eq(entry.meta.mcp.required_scopes[1], spec[3])
                test.eq("state." .. tool.access, spec[3])
                local input = assert(json.decode(entry.meta.input_schema))
                test.eq(assert(canonical_json.encode(input)), assert(canonical_json.encode(schemas[spec[1]].input)))
            end
            for method, examples in pairs(fixtures) do
                for _, input in ipairs(examples.valid) do test.is_true(json.validate(schemas[method].input, input) == true) end
                for _, input in ipairs(examples.invalid) do test.is_false(json.validate(schemas[method].input, input) == true) end
            end
        end)

        test.it("offers a separate public policy for the exact Time tools", function()
            local id = SECURITY .. "tool_access"
            local policy = assert(registry.get(id))
            test.eq(policy.kind, "security.policy")
            test.eq(policy.meta.title, "Work Time tools")
            test.eq(policy.meta.surface, "kickside.work.time")
            test.eq(policy.meta.intent, "tool_access")
            test.is_nil(policy.meta.private)
            test.eq(#(policy.data.groups or {}), 0)
            for _, included in ipairs(assert(registry.get(SECURITY .. "module_access")).meta.includes) do
                test.neq(included, id)
            end
            for _, target in ipairs(assert(registry.get(SECURITY .. "user_security_scope")).data.targets) do
                test.neq(target.entry, id)
            end
            local binding = assert(assert(contract.get("kickside.work:plugin")):open(PLUGIN))
            local tools = assert(binding:describe(table.create(0, 1))).capabilities.tools
            local expected = {}
            for _, tool in ipairs(tools) do expected[tool.id] = true end
            for _, resource in ipairs(policy.data.policy.resources) do
                test.is_true(expected[resource] == true, resource)
                expected[resource] = nil
            end
            test.is_nil(next(expected))
        end)

        test.it("runs tools and HTTP with the same authenticated worklog ownership and validation", function()
            local owner = scoped.admin()
            local board = scoped.board(owner)
            local applied = owner.http("POST", "/" .. board.id .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
            })
            test.eq(applied.status, 200, applied.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local item = steps.create(board, "task")
            local caller = scoped.member(true)
            assert(board.call("grant", { subject_id = caller.id, mask = 3 }))
            local input = { board_id = board.id, item = item, minutes = 10, key = "tool",
                work_date = time.now():utc():format("2006-01-02") }
            local result, err = caller.call("tool.log_time", input)
            assert(result, steps.detail(err))
            test.is_true(result.success)
            local entry = assert(registry.get(TRAITS .. "log_time"))
            test.is_true(json.validate(assert(json.decode(entry.meta.output_schema)), result) == true)

            local path = "/" .. board.id .. "/time/worklogs"
            local listed = caller.http("GET", path .. "?item=" .. item)
            test.eq(listed.status, 200, listed.raw)
            test.eq(listed.body.data.entries[1].person, caller.id)
            test.eq(listed.body.data.entries[1].id, result.id)
            input.person = owner.id
            local spoofed = caller.http("POST", path, input)
            test.eq(spoofed.status, 400, spoofed.raw)
            input.person, input.key = nil, "http"
            local created = caller.http("POST", path, input)
            test.eq(created.status, 200, created.raw)
            local worklog = path .. "/" .. created.body.data.id
            local edited = caller.http("PATCH", worklog, { expected_version = 1, minutes = 12 })
            test.eq(edited.status, 200, edited.raw)
            test.eq(edited.body.data.version, 2)
            local conflict = caller.http("DELETE", worklog, { expected_version = 1 })
            test.eq(conflict.status, 409, conflict.raw)
            test.eq(conflict.body.details.code, "worklog_version_conflict")
            local deleted = caller.http("DELETE", worklog, { expected_version = 2 })
            test.eq(deleted.status, 200, deleted.raw)
            local missing = caller.http("PATCH", worklog, { expected_version = 2, minutes = 12 })
            test.eq(missing.status, 404, missing.raw)
            test.eq(missing.body.details.code, "worklog_not_found")
            local outsider = scoped.member().http("GET", path .. "?item=" .. item)
            test.eq(outsider.status, 403, outsider.raw)
        end)

        test.it("logs time over HTTP with board WRITE alone", function()
            local owner = scoped.admin()
            local board = scoped.board(owner)
            local route = "/" .. board.id
            local applied = owner.http("POST", route .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
            })
            test.eq(applied.status, 200, applied.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local item = steps.create(board, "task")
            local writer, reader, outsider = scoped.member(), scoped.member(), scoped.member()
            steps.call(board, "grant", { subject_id = writer.id, mask = 3 })
            steps.call(board, "grant", { subject_id = reader.id, mask = 1 })

            local path = route .. "/time/worklogs"
            local input = { item = item, minutes = 15, key = "board-write",
                work_date = time.now():utc():format("2006-01-02") }
            local binding = assert(assert(contract.get("kickside.work:plugin")):open(PLUGIN))
            local tools = assert(binding:describe(table.create(0, 1))).capabilities.tools
            for _, tool in ipairs(tools) do
                test.eq(writer.scope:evaluate(writer.actor, "registry.get", tool.id), "undefined", tool.id)
                test.eq(writer.scope:evaluate(writer.actor, "registry.find", tool.id), "undefined", tool.id)
                local output, err = writer.call("tool." .. tool.id:sub(#TRAITS + 1), { board_id = board.id })
                test.is_nil(output, tool.id)
                test.eq(assert(err):kind(), errors.PERMISSION_DENIED, tool.id)
            end
            local context = writer.http("GET", route .. "/time/context?item=" .. item)
            test.eq(context.status, 200, context.raw)
            test.is_true(context.body.data.can_log)
            local read_only = reader.http("POST", path, input)
            test.eq(read_only.status, 403, read_only.raw)
            local denied = outsider.http("POST", path, input)
            test.eq(denied.status, 403, denied.raw)
            local created = writer.http("POST", path, input)
            test.eq(created.status, 200, created.raw)

            local listed = writer.http("GET", path .. "?item=" .. item)
            test.eq(listed.status, 200, listed.raw)
            test.eq(#listed.body.data.entries, 1)
            test.eq(listed.body.data.entries[1].id, created.body.data.id)
            test.eq(listed.body.data.entries[1].person, writer.id)
        end)

        test.it("returns effective Time settings, date bounds and the caller's permission to log", function()
            local owner = scoped.admin()
            local board = scoped.board(owner)
            local route = "/" .. board.id
            local path = route .. "/time/context"
            local inactive = owner.http("GET", path)
            test.eq(inactive.status, 404, inactive.raw)
            test.eq(inactive.body.details.code, "plugin_inactive")
            local applied = owner.http("POST", route .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { rounding_minutes = 15, entry_visibility = "self", item_types = { "task" } } },
            })
            test.eq(applied.status, 200, applied.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local item, epic = steps.create(board, "task"), steps.create(board, "epic")
            local context = owner.http("GET", path .. "?item=" .. item)
            test.eq(context.status, 200, context.raw)
            local data = context.body.data
            test.is_true(json.validate(schemas.context.output, data) == true)
            test.eq(data.rounding_minutes, 15)
            test.eq(data.entry_visibility, "self")
            test.eq(data.capabilities.sprints, registry.get("kickside.work.planning:sprint_reference") ~= nil)
            local now = time.now():utc()
            test.eq(data.max_date, now:format("2006-01-02"))
            test.eq(data.min_date, now:add(-364 * 24 * time.HOUR):format("2006-01-02"))
            test.is_true(data.can_log)
            test.is_false(owner.http("GET", path .. "?item=" .. epic).body.data.can_log)
            test.eq(owner.http("GET", path .. "?unexpected=1").status, 400)
            test.eq(owner.http("GET", path .. "?item=missing").status, 404)

            local member = scoped.member()
            test.eq(member.http("GET", path).status, 403)
            assert(board.call("grant", { subject_id = member.id, mask = 1 }))
            local reply = member.http("GET", path .. "?item=" .. item)
            test.eq(reply.status, 200, reply.raw)
            test.is_false(reply.body.data.can_log)
            assert(board.call("grant", { subject_id = member.id, mask = 3 }))
            reply = member.http("GET", path .. "?item=" .. item)
            test.eq(reply.status, 200, reply.raw)
            test.is_true(reply.body.data.can_log)
            test.is_true(member.http("GET", path).body.data.can_log)
            local direct = assert(member.call("time.context", { item = item }, board.id))
            test.eq(assert(canonical_json.encode(direct)), assert(canonical_json.encode(reply.body.data)))
        end)

        test.it("quotes all CSV cells and neutralizes formulas in resolved display names", function()
            local admin = scoped.admin(' =HYPERLINK("link")')
            local board = scoped.board(admin)
            local route = "/" .. board.id
            local active = admin.http("POST", route .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
            })
            test.eq(active.status, 200, active.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local item = steps.create(board, "task")
            local today = time.now():utc():format("2006-01-02")
            local logged = admin.http("POST", route .. "/time/worklogs", {
                item = item, key = "formula-name", minutes = 25, work_date = today,
            })
            test.eq(logged.status, 200, logged.raw)
            local export = admin.http("GET", route .. "/time/export.csv?group_by=person_week&from=" .. today .. "&to=" .. today)
            test.eq(export.status, 200, export.raw)
            test.is_true(export.raw:find('"' .. "'" .. ' =HYPERLINK(""link"")"', 1, true) ~= nil, export.raw)
            test.is_true(export.raw:find('"1","25"', 1, true) ~= nil, export.raw)
        end)

        test.it("returns a structured HTTP error when a CSV report request is invalid", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            local reply = admin.http("GET", "/" .. board.id .. "/time/export.csv?group_by=sprint")
            test.eq(reply.status, 400, reply.raw)
            test.is_false(reply.body.success)
            test.eq(reply.body.details.code, "invalid_time_query")
        end)

        test.it("preserves the signed estimate values Work admits in the read schemas", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            local route = "/" .. board.id
            local active = admin.http("POST", route .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
            })
            test.eq(active.status, 200, active.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local item = steps.create(board, "task", { time_original_minutes = -1, time_remaining_minutes = -2 })
            local summary = admin.http("POST", route .. "/time/summary", { items = { item } })
            test.eq(summary.status, 200, summary.raw)
            test.is_true(json.validate(schemas.summary.output, summary.body.data) == true)
            test.eq(summary.body.data.items[1].original_minutes, -1)
            test.eq(summary.body.data.items[1].remaining_minutes, -2)
            test.is_false(summary.body.data.items[1].over_estimate)
            local totals = admin.http("POST", route .. "/time/totals", { item = item })
            test.eq(totals.status, 200, totals.raw)
            test.is_true(json.validate(schemas.totals.output, totals.body.data) == true)
            local today = time.now():utc():format("2006-01-02")
            local export = admin.http("GET", route .. "/time/export.csv?group_by=board&from=" .. today .. "&to=" .. today)
            test.eq(export.status, 200, export.raw)
            test.is_true(export.raw:find('"board_id"', 1, true) ~= nil)
        end)
    end)
end)

M.empty_export = test.run_cases(function()
    test.describe("Time CSV export", function()
        test.it("exports a zero board row for a window with no logged time", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            local active = admin.http("POST", "/" .. board.id .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
                plugin_configs = { [PLUGIN] = { item_types = { "task" } } },
            })
            test.eq(active.status, 200, active.raw)
            steps.wait_for(board.id, "Time attachment ready", function()
                return steps.call(board, "plugin_context", { plugin = PLUGIN }).lifecycle.state == "ready"
            end)
            local today = time.now():utc():format("2006-01-02")
            local reply = admin.http("GET", "/" .. board.id .. "/time/export.csv?group_by=board&from=" .. today .. "&to=" .. today)
            test.eq(reply.status, 200, reply.raw)
            test.eq(reply.raw, '"board_id","sprint","person","person_name","week","entry_count","minutes","original_minutes","points"\r\n'
                .. '"' .. board.id .. '","","","","","0","0","",""\r\n')
        end)
    end)
end)

return M
