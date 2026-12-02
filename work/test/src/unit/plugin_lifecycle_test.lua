-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")

local function define()
    test.describe("plugin lifecycle batches", function()
        local original: registry.Entry?
        local function restore_binding()
            if original then
                local restore = assert(registry.snapshot()):changes()
                restore:update(original)
                assert(restore:apply())
                original = nil
            end
        end
        test.after_each(restore_binding)

        test.it("reports a retryable attach failure until Core Jobs retries it", function()
            local h = scoped.board(scoped.admin())
            local plugin = "app:folding_plugin"
            original = assert(registry.get(plugin))
            local failing = assert(registry.get(plugin))
            failing.data.contracts[1].methods.attached = "app:retryable_plugin_attach"
            local changes = assert(registry.snapshot()):changes()
            changes:update(failing)
            assert(changes:apply())

            steps.call(h, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            local job_id = steps.board_job(h.id, "kickside.work.jobs:plugins")
            steps.wait_for_job(job_id, function(job): boolean
                return job.status == "pending" and job.scheduled_at ~= nil and job.last_error ~= nil
            end, "8s")
            local failed = steps.call(h, "plugin_context", { plugin = plugin }).lifecycle
            test.eq(failed.state, "failed")
            test.eq(failed.error.code, "fixture_attach_unavailable")

            restore_binding()
            steps.wait_for_job(job_id, function(job): boolean
                return job.status == "pending" and job.scheduled_at == nil and job.last_error == nil
            end)
            test.eq(steps.call(h, "plugin_context", { plugin = plugin }).lifecycle.state, "ready")
        end)

        test.it("keeps the attachment ready when two batches register the same plugin", function()
            local session = scoped.admin("app:plugin_lifecycle_job_call")
            local h = scoped.board(session)
            local plugin = "app:folding_plugin"
            steps.call(h, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            local batches: { funcs.Future } = {}
            for index = 1, 2 do
                batches[index] = assert(session.async_call("direct",
                    { target = "kickside.work.jobs:plugins_batch", input = { board_id = h.id } }, h.id))
            end
            for _, batch in ipairs(batches) do
                batch:response():receive()
                local result, err = batch:result()
                assert(result, steps.detail(err))
            end
            steps.plugins_settled(h)
            local state = steps.call(h, "plugin_context", { plugin = plugin })
            test.eq(state.lifecycle.state, "ready")
            test.not_nil(state.attachment_id)
        end)
    end)
end

local function unavailable(): (boolean?, error?)
    return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true, message = "Plugin attachment is unavailable",
        details = { code = "fixture_attach_unavailable" } })
end

return { run = test.run_cases(define), unavailable = unavailable }
