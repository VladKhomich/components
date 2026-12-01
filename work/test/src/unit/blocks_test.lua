-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local blocks = require("blocks")
local funcs = require("funcs")
local registry = require("registry")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")

local WAIT = "kickside.work.blocks:wait_for_item"

local function define()
    test.describe("Work Blocks", function()
        test.it("resolves the wait cursor for a board reader without exposing the Core cursor", function()
            local h = scoped.board(scoped.admin(), fixture.workflow(fixture.fresh_prefix()))
            local item = steps.create(h, "task", { title = "Target" })
            local reader = scoped.member()
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local writer = scoped.member()
            assert(h.call("grant", { subject_id = writer.id, mask = 2 }))
            for _, holder in ipairs({ { reader, 1 }, { writer, 2 } }) do
                local caller, mask = holder[1], holder[2]
                local context = assert(caller.call("contract_request", {
                    contract = "kickside.component:component_service", method = "get_access_context",
                    value = { component_id = h.id, access_mask = mask, include_context = true },
                }))
                test.is_true(context.success)
                test.eq(context.access_level, mask)
                test.is_nil(context.context._execution_identity)
            end
            local written = assert(writer.call("apply", {
                key = "write-only-context", ops = { { op = "create", type = "task", values = { title = "Writer" } } },
            }, h.id))
            test.eq(written.outcomes[1].status, "applied")
            local replayed = assert(writer.call("apply", {
                key = "write-only-context", ops = { { op = "create", type = "task", values = { title = "Writer" } } },
            }, h.id))
            test.eq(replayed.outcomes[1].item, written.outcomes[1].item)
            local raw, denial = reader.call("contract_request", {
                contract = "kickside.core:threads", method = "get_projection_cursor",
                value = { thread_id = h.id, kind = "kickside.work:board_model" },
            })
            test.is_nil(raw)
            test.eq(denial:kind(), errors.PERMISSION_DENIED)

            local plan = blocks.plan({ block_id = WAIT, config = {} })
            assert(plan)
            local caller = funcs.new():with_actor(reader.actor):with_scope(reader.scope)
            local result, err = caller:call(assert(plan.config.func_id), {
                input = { board_id = h.id, item = item, state = "doing" }, config = { timeout_ms = 500 },
            })
            assert(result, steps.detail(err))
            test.eq(result.status, "timed_out")
            test.eq(result.cursor.seq, assert(reader.call("get", { item = { id = item } }, h.id)).as_of)

            local cursor_entry = "kickside.work.read:projection_cursor"
            local entry = assert(registry.get(cursor_entry))
            test.eq(entry.kind, "function.lua")
            local cursor, direct_denial = caller:call(cursor_entry, { board_id = h.id, kind = "kickside.work:board_model" })
            test.is_nil(cursor)
            test.eq(direct_denial:kind(), errors.PERMISSION_DENIED)
        end)
    end)
end

return { run = test.run_cases(define) }
