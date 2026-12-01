-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local rows = require("rows")
local steps = require("steps")
local registry = require("registry")
local security = require("security")

local FRAMEWORK_CALLBACKS = { "kickside.work.persist:projection", "kickside.work.binding:projection_committed", "kickside.work.command:sync", "kickside.work.command:sync_position",
                "kickside.work.jobs:owner", "kickside.work.binding:delete_func",
                "kickside.work.jobs:migrate", "kickside.work.jobs:migrate_batch", "kickside.work.jobs:bulk",
                "kickside.work.jobs:move", "kickside.work.jobs:pack", "kickside.work.jobs:operation_batch",
                "kickside.work.jobs:reindex", "kickside.work.jobs:reindex_batch", "kickside.work.jobs:recompute",
                "kickside.work.jobs:recompute_batch", "kickside.work.jobs:rebalance", "kickside.work.jobs:rebalance_batch",
                "kickside.work.jobs:process", "kickside.work.jobs:advance", "kickside.work.jobs:process_batch", "kickside.work.jobs:advance_batch" }

local function define()
    test.describe("module access", function()
        test.it("grants discovery on public entries and hides internal functions and policies", function()
            local policy = assert(registry.get("kickside.work.security:module_access"))
            local public_bindings = {
                board = true, registry = true, view = true, items = true, changes = true,
                items_port = true, changes_port = true,
            }
            local public_root_libraries = { client = true, types = true }
            local listed: { [string]: boolean } = {}
            for _, id in ipairs(policy.data.policy.resources) do
                test.is_nil(listed[id], id)
                listed[id] = true
                local entry = assert(registry.get(id))
                local namespace, name = id:match("^([^:]+):(.+)$")
                local public = namespace == "kickside.work" and (entry.kind == "contract.definition"
                        or entry.kind == "ns.definition" or public_root_libraries[name])
                    or namespace == "kickside.work.api" and entry.kind == "http.endpoint"
                    or namespace == "kickside.work.binding" and public_bindings[name]
                    or namespace == "kickside.work.events" and name ~= "item.checked"
                    or namespace == "kickside.work.settings" and entry.meta.type == "kickside.settings:definition"
                    or namespace == "kickside.work.sink" and (entry.kind == "contract.binding" or name == "items_port")
                    or id == "kickside.work.blocks:wait_for_item"
                test.is_true(public == true, id)
                test.is_nil(entry.meta.private, id)
                test.is_nil(entry.meta.service_only, id)
            end
            local member, outsider = scoped.member(), scoped.outsider()
            local public = { kind = "contract.definition", id = "kickside.work:board" }
            test.eq(#assert(member.call("discover", public)), 1)
            test.eq(#assert(outsider.call("discover", public)), 0)
            for _, target in ipairs({
                { kind = "registry.entry", id = "kickside.work.persist:config" },
                { kind = "library.lua", id = "kickside.work.persist:db" },
                { kind = "function.lua", id = "kickside.work.binding:apply" },
                { kind = "security.policy", id = "kickside.work.security:apply_output_publish" },
            }) do
                test.eq(#assert(member.call("discover", target)), 0, target.id)
            end
        end)

        test.it("does not grant runtime authority to undeclared future resources", function()
            local policy = assert(security.policy("kickside.work.security:module_runtime"))
            local actor = security.new_actor("work-member", {})
            for _, action in ipairs({ "registry.get", "registry.find", "funcs.call", "funcs.security", "contract.call" }) do
                test.eq(policy:evaluate(actor, action, "kickside.work.binding:undeclared_future_resource"), "undefined", action)
            end
        end)

        test.it("refuses direct member callback and barrier invocation before changing the board", function()
            local h = scoped.board(scoped.admin())
            local member = scoped.member()
            local before = rows.scalar("SELECT applied_seq AS n FROM kickside_work_board WHERE board_id = $1", { h.id })
            for _, target in ipairs(FRAMEWORK_CALLBACKS) do
                local _, err = member.call("direct", { target = target, input = {
                    board_id = h.id, thread_id = h.id, range = { to_seq = before + 1000000 }, events = {},
                } }, h.id)
                test.not_nil(err, target)
                test.eq(err:kind(), errors.PERMISSION_DENIED, target .. " " .. steps.detail(err))
                test.eq(rows.scalar("SELECT applied_seq AS n FROM kickside_work_board WHERE board_id = $1", { h.id }), before, target)
            end
        end)

        test.it("reserves framework callbacks for the framework invocation frame", function()
            local policy = assert(security.policy("kickside.work.security:module_runtime"))
            local actor = security.new_actor("work-member", {})
            for _, id in ipairs(FRAMEWORK_CALLBACKS) do
                test.eq(policy:evaluate(actor, "funcs.call", id), "undefined", id)
            end
        end)

        test.it("reserves board metadata, stage setup and plugin reconciliation calls for their service frames", function()
            local policy = assert(security.policy("kickside.work.security:module_runtime"))
            local actor = security.new_actor("work-member", {})
            for _, id in ipairs({
                "kickside.work.command:publish_meta", "kickside.work.command:stage_binding",
                "kickside.work.command:stage_binding_preflight", "kickside.work.command:stage_binding_selected",
                "kickside.work.jobs:plugin_projections",
            }) do
                test.eq(policy:evaluate(actor, "funcs.call", id), "undefined", id)
            end
        end)
    end)
end

return { run = test.run_cases(define) }
