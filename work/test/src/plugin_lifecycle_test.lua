-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local funcs = require("funcs")
local jobs = require("jobs")
local registry = require("registry")
local revision = require("revision")
local scoped = require("scoped")
local steps = require("steps")

local PLUGIN = "app:work_plugin"
local FIRST = "app:retire_first"
local SECOND = "app:retire_second"

local function define()
    test.describe("plugin lifecycle batches", function()
        test.it("registers and removes declared projections across bounded runs", function()
            local h = fixture.board()
            local settings = { "plugin_projection_batch", "plugin_discovery_batch", "plugin_batches_per_run" }
            for _, key in ipairs(settings) do
                test.is_true(steps.call(h, "set_setting", { namespace = "kickside.work", key = key, value = 1 }).success)
            end
            local original = revision.revise(PLUGIN, function(meta)
                meta.capabilities.projections = {
                    { kind = FIRST, worker = "app:plugin_projection_worker", input = "state" },
                    { kind = SECOND, worker = "app:plugin_projection_worker", input = "state" },
                }
            end)

            steps.call(h, "apply_schema", { declaration = { plugins = { { use = PLUGIN } } } })
            local job = steps.board_job(h.id, "kickside.work.jobs:plugins")
            steps.wait_for_slot(job)
            local context = steps.call(h, "plugin_context", { plugin = PLUGIN })
            local registered = assert(jobs.get_job(job)).execution_seq
            steps.call(h, "apply_schema", { declaration = { plugins = {} } })
            steps.wait_for_slot(job)
            local removed = assert(jobs.get_job(job)).execution_seq
            local projections = steps.call(h, "contract_request", {
                contract = "kickside.core:threads", method = "list_projections",
                value = { thread_id = h.id },
            }).projections
            local changes = assert(registry.snapshot()):changes()
            changes:update(original)
            assert(changes:apply())
            for _, key in ipairs(settings) do
                test.is_true(steps.call(h, "unset_setting", { namespace = "kickside.work", key = key }).success)
            end

            test.eq(context.lifecycle.state, "ready")
            test.not_nil(context.projections[FIRST])
            test.not_nil(context.projections[SECOND])
            test.is_true(registered >= 2)
            test.is_true(removed >= registered + 2)
            for _, projection in ipairs(projections) do
                test.neq(projection.kind, FIRST)
                test.neq(projection.kind, SECOND)
            end
        end)
        test.it("converges a committed plugin intent through its Jobs slot", function()
            local h = fixture.board()
            local plugin = "app:folding_plugin"
            steps.call(h, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            steps.plugins_settled(h)
            local state = steps.call(h, "plugin_context", { plugin = plugin })
            test.eq(state.lifecycle.state, "ready")
            test.not_nil(state.attachment_id)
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

return { run = test.run_cases(define) }
