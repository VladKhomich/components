-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local funcs = require("funcs")
local jobs = require("jobs")
local registry = require("registry")
local security = require("security")
local scoped = require("scoped")
local test = require("test")
local time = require("time")
local types = require("types")

local CONTRACT = "kickside.pim:plugin"
local PLUGIN = "app.discovery:plugin"
local MANIFEST = "app.discovery:manifest"
local POLICY = "app.discovery:admission"
local DESCRIBE = "app.discovery:describe"
local VALIDATE = "app.discovery:validate_config"
local SOURCE = [[
return {
    describe = function()
        return {
            interface_version = 1, title = "Runtime shelf",
            attachment = "app:empty_plugin_attachment", manifest = "app.discovery:manifest",
            config_schema = { type = "object", properties = { bin = { type = "string" } }, additionalProperties = false },
        }
    end,
    validate_config = function(request)
        if request.config.bin == "closed" then
            return nil, errors.new({ kind = errors.INVALID, message = "Bin is closed",
                details = { code = "plugin_config_invalid", field = "bin" } })
        end
        return {}
    end,
    lifecycle = function() return {} end,
}
]]
local LIFECYCLE = "app.discovery:lifecycle"

local function install(manifest: string?)
    local source = manifest and SOURCE:gsub(MANIFEST, manifest) or SOURCE
    local changes = assert(registry.snapshot()):changes()
    for _, item in ipairs({ { DESCRIBE, "describe" }, { VALIDATE, "validate_config" }, { LIFECYCLE, "lifecycle" } }) do
        changes:create({ id = item[1], kind = "function.lua", meta = {},
            data = { source = source, method = item[2] } })
    end
    changes:create({ id = PLUGIN, kind = "contract.binding", meta = {},
        data = { contracts = { { contract = CONTRACT,
            methods = { describe = DESCRIBE, validate_config = VALIDATE, attached = LIFECYCLE, detached = LIFECYCLE } } } } })
    changes:create({ id = MANIFEST, kind = "registry.entry",
        meta = { type = "kickside.pim.plugin", attachment = "app:empty_plugin_attachment", binding = PLUGIN } })
    assert(changes:apply())
end

local function admit()
    local changes = assert(registry.snapshot()):changes()
    changes:create({ id = POLICY, kind = "security.policy", meta = { private = true },
        data = { groups = { "kickside.pim.security:plugins" },
            policy = { resources = { PLUGIN }, actions = { "contract.open" }, effect = "allow" } } })
    assert(changes:apply())
end

local function remove(ids: { string })
    local changes = assert(registry.snapshot()):changes()
    for _, id in ipairs(ids) do changes:delete(id) end
    assert(changes:apply())
end

local function find(plugins: { types.PluginView }, id: string): types.PluginView?
    for _, plugin in ipairs(plugins) do
        if plugin.plugin == id then return plugin end
    end
    return nil
end

local function open_without_group(request: { binding: string }): (boolean?, error?)
    local definition = assert(contract.get(CONTRACT))
    local binding, open_err = definition:open(request.binding)
    if open_err then return nil, open_err end
    return binding ~= nil, nil
end

local function open_job(input: { payload: { binding: string } }): ({ done: boolean }?, error?)
    local opened, err = open_without_group(input.payload)
    if not opened and err and err:kind() == errors.PERMISSION_DENIED then return { done = true }, nil end
    return nil, errors.new({ kind = errors.INTERNAL, message = "job did not observe plugin admission refusal", cause = err })
end

local function define()
    test.describe("plugin contract discovery", function()
        test.after_each(function()
            local snapshot = assert(registry.snapshot())
            local changes = snapshot:changes()
            local installed = registry.get(PLUGIN)
            if installed then
                for _, id in ipairs({ POLICY, PLUGIN, MANIFEST, DESCRIBE, VALIDATE, LIFECYCLE }) do
                    if registry.get(id) then changes:delete(id) end
                end
                assert(changes:apply())
            end
        end)

        test.it("reads an admitted plugin's description through schema options", function()
            local h = scoped.catalog(scoped.member(), true)
            local options = assert(h.call("schema_options", {})) :: types.SchemaOptions
            local shelf = assert(find(options.plugins, "app:probe_shelf_plugin"))
            test.eq(shelf.interface_version, 1)
            test.eq(shelf.title, "Shelf")
            test.eq(shelf.category, "Stock")
            local ids = assert(contract.find_implementations(CONTRACT))
            test.is_true(table.concat(ids, " "):find(shelf.plugin, 1, true) ~= nil)
        end)

        test.it("discovers a runtime binding and follows its admission policy on the next request", function()
            local session = scoped.member()
            local h = scoped.catalog(session, true)
            install()
            local ids = assert(contract.find_implementations(CONTRACT))
            test.is_true(table.concat(ids, " "):find(PLUGIN, 1, true) ~= nil)
            local unadmitted = assert(h.call("schema_options", {})) :: types.SchemaOptions
            test.is_nil(find(unadmitted.plugins, PLUGIN))
            local rejected, refusal = h.call("plan_schema", { declaration = { plugins = { { use = PLUGIN } } } })
            test.is_nil(rejected)
            test.eq(assert(refusal):details().code, "plugin_not_admitted")

            admit()
            local available = assert(h.call("schema_options", {})) :: types.SchemaOptions
            test.eq(assert(find(available.plugins, PLUGIN)).title, "Runtime shelf")
            local scope = assert(security.new_scope({ assert(security.policy("app:plugin_open_probe_authority")) }))
            local _, denied = funcs.new():with_actor(session.actor):with_scope(scope)
                :call("app:plugin_open_nogroup", { binding = PLUGIN })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)

            assert(h.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))
            local context: types.PluginContext? = nil
            for _ = 1, 300 do
                context = assert(h.call("plugin_context", { plugin = PLUGIN })) :: types.PluginContext
                if context.lifecycle.state ~= "pending" then break end
                time.sleep("10ms")
            end
            local current_context = assert(context)
            test.eq(current_context.lifecycle.state, "ready", tostring(current_context.lifecycle.error and current_context.lifecycle.error.code))
            test.not_nil(current_context.attachment_id)
            local _, invalid = h.call("configure_plugin", { plugin = PLUGIN, config = { bin = "closed" } })
            test.eq(assert(invalid):kind(), errors.INVALID)
            test.eq(invalid:details().code, "plugin_config_invalid")
            test.eq(invalid:details().field, "bin")

            remove({ POLICY })
            local hidden = assert(h.call("schema_options", {})) :: types.SchemaOptions
            local current = assert(find(hidden.plugins, PLUGIN))
            test.is_true(current.active)
            test.is_false(current.installed)
            test.eq(assert(current.problem).code, "plugin_not_admitted")
            local schema = assert(h.call("get_schema", {})) :: types.SchemaView
            test.eq(assert(assert(find(schema.plugins, PLUGIN)).problem).code, "plugin_not_admitted")
        end)

        test.it("refuses an admitted binding from a job without the plugins group", function()
            install()
            admit()
            local h = scoped.catalog(scoped.member(), true)
            local options = assert(h.call("schema_options", {})) :: types.SchemaOptions
            test.not_nil(find(options.plugins, PLUGIN))
            local job = assert(jobs.enqueue({ namespace = "pim", scope = "plugin-admission-test", key = h.id,
                owner_locator = { kind = "component", id = h.id }, thread_id = h.id,
                job_type = "app:plugin_open_job", immutable_payload = { binding = PLUGIN }, max_attempts = 1 }))
            local deadline = time.now():add(30 * time.SECOND)
            while time.now():before(deadline) do
                local state = assert(jobs.get_job(job.id))
                if state.status == "done" then return end
                assert(state.status ~= "dead", tostring(state.last_error))
                time.sleep("50ms")
            end
            error("plugin admission probe job did not complete")
        end)

        test.it("refuses a custody manifest from another namespace", function()
            install("app:probe_shelf_plugin")
            admit()
            local h = scoped.catalog(scoped.member(), true)
            local options = assert(h.call("schema_options", {})) :: types.SchemaOptions
            test.is_nil(find(options.plugins, PLUGIN))
            local plan, refusal = h.call("plan_schema", { declaration = { plugins = { { use = PLUGIN } } } })
            test.is_nil(plan)
            test.eq(assert(refusal):details().code, "plugin_invalid")
            test.eq(refusal:details().field, "manifest")
        end)

        test.it("refuses a secret config schema in the plugin description", function()
            local h = scoped.catalog(scoped.member(), true)
            local _, refused = h.call("plan_schema", { declaration = { plugins = { { use = "app:probe_leaky_plugin" } } } })
            test.eq(assert(refused):kind(), errors.INVALID)
            test.eq(refused:details().field, "config_schema")
        end)
    end)
end

return { run = test.run_cases(define), open_without_group = open_without_group, open_job = open_job }
