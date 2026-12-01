-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local attachments = require("attachments")

local function define()
    local extension_case = fixture.bare_profile() and test.it_skip or test.it
    test.describe("component configuration", function()
        extension_case("refuses attachment association mismatches before configuration or deletion", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            local other = scoped.board(admin)
            local plugin = "app:work_plugin"
            assert(h.call("apply_schema", { declaration = { plugins = { { use = plugin } } }, plugin_configs = { [plugin] = { threshold = 3 } } }))
            local attachment = assert(h.call("get_schema", {})).plugins[1].attachment_id
            steps.plugins_settled(h)
            test.eq(steps.call(h, "get_schema", {}).plugins[1].lifecycle.state, "ready")
            local original = assert(admin.call("attachment_context", { id = attachment }))
            local meta = assert(admin.call("get_meta", {}, attachment))
            for _, active in ipairs({ 1, 0 }) do
                for _, mismatch in ipairs({ "implementation", "board", "plugin" }) do
                    local desired_board = mismatch == "board" and other.id or h.id
                    local desired_plugin = mismatch == "plugin" and "app:other_plugin" or plugin
                    local desired_impl = mismatch == "implementation" and "app:other_attachment" or meta.impl_id
                    local row = { attachment_id = attachment, plugin = desired_plugin, impl_id = desired_impl, config = original.config,
                        active = active == 1, revision = 2, applied_revision = 1, lifecycle = { state = "pending" } }
                    local err
                    if active == 1 then
                        err = attachments.ensure(desired_board, row)
                    else
                        err = attachments.remove(desired_board, row, function()
                            error("detach ran before the attachment association was verified")
                        end)
                    end
                    test.not_nil(err, mismatch)
                    test.eq(err:kind(), errors.CONFLICT, mismatch)
                    test.eq(err:details().code, "attachment_mismatch", mismatch)
                    test.eq(steps.call(h, "get_schema", {}).plugins[1].lifecycle.state, "ready")
                    local context = assert(admin.call("attachment_context", { id = attachment }))
                    test.eq(context.board_id, original.board_id)
                    test.eq(context.plugin, original.plugin)
                    test.eq(context.config.threshold, original.config.threshold)
                    test.eq(assert(admin.call("get_meta", {}, attachment)).meta.owner, h.id)
                end
            end
        end)
    end)
end
return { run = test.run_cases(define) }
