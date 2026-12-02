-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local contract = require("contract")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local PLUGIN = "kickside.work.time:plugin"

local function define()
    test.describe("Work Time lifecycle wiring", function()
        test.it("provisions an active passwordless member with member-only access", function()
            local member = scoped.member()
            local users = assert(assert(contract.get("kickside.users:user_provisioning")):open())
            local loaded = assert(users:get_user({ identifier = member.id }))
            test.is_true(loaded.ok)
            test.eq(loaded.user.status, "active")
            test.is_false(loaded.user.has_password)
            test.eq(#loaded.user.security_groups, 1)
            test.eq(loaded.user.security_groups[1], "kickside.security.groups:members")
            local prefix = fixture.fresh_prefix()
            local _, denied = member.call("create", {
                title = "Unprivileged board", idempotency_key = prefix, declaration = fixture.declaration(prefix),
            })
            local failure = assert(denied)
            test.eq(failure:kind(), errors.PERMISSION_DENIED)
            test.eq(failure:details().code, "board_creation_denied")
        end)

        test.it("lets a member discover both Work Time Automation triggers", function()
            local ports = assert(scoped.member().call("automation_ports", {}))
            local found: { [string]: string } = {}
            for _, port in ipairs(ports) do found[port.id] = port.data.event end
            local events = "kickside.work.time.events:"
            test.eq(found[events .. "worklog_changed_port"], events .. "worklog.changed")
            test.eq(found[events .. "over_estimate_port"], events .. "time.over_estimate")
        end)

        test.it("registers a Work-managed projection when a board enables Time", function()
            local admin = scoped.admin()
            local board = scoped.board(admin)
            local reply = admin.http("POST", "/" .. board.id .. "/apply_schema", {
                declaration = { plugins = { { use = PLUGIN } } },
            })
            test.eq(reply.status, 200, reply.raw)
            local projection: steps.PluginView? = nil
            steps.wait_for(board.id, "Time attachment ready", function()
                local options = steps.call(board, "schema_options", {})
                for _, plugin in ipairs(options.plugins) do
                    if plugin.plugin == PLUGIN and plugin.lifecycle.state == "ready" then
                        projection = plugin
                        return true
                    end
                end
                return false
            end)
            local plugin = assert(projection)
            test.is_true(plugin.active)
            test.is_true(next(plugin.projections) ~= nil, "Work did not register a Time projection")
            for _, state in pairs(plugin.projections) do
                test.is_nil(state.error)
            end
        end)

        test.it("declares teardown on the attachment binding used by Work", function()
            local manifest = assert(registry.get("kickside.work.time:attachment_manifest"))
            local binding = assert(registry.get(manifest.meta.attachment :: string))
            local found = false
            for _, method in ipairs(binding.data.contracts) do
                if method.contract == "kickside.contract:deletable" then
                    found = type(method.methods.delete) == "string"
                end
            end
            test.is_true(found, "Time's attachment has no deletable callback")
        end)
    end)
end

return { run = test.run_cases(define) }
