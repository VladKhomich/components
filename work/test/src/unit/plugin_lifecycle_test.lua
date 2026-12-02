-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local scoped = require("scoped")
local steps = require("steps")

local function define()
    test.describe("plugin lifecycle batches", function()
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
