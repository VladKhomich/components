-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local fixture = require("fixture")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local JOINED = "app:discovery_plugin"
local UNJOINED = "app:unjoined_plugin"
local POLICY = "app:discovery_plugin_open"

local function option(board: fixture.Handle, id: string): steps.Map?
    local schema = steps.call(board, "schema_options", {})
    for _, plugin in ipairs(schema.plugins) do
        if plugin.plugin == id then return plugin :: steps.Map end
    end
    return nil
end

local function define()
    test.describe("Work plugin discovery", function()
        local restore: registry.Entry?
        test.after_each(function()
            if restore then
                local changes = assert(registry.snapshot()):changes()
                changes:create(restore)
                assert(changes:apply())
                restore = nil
            end
        end)

        test.it("shows describe data only for admitted implementations", function()
            local board = scoped.board(scoped.admin())
            local found = false
            for _, id in ipairs(assert(contract.find_implementations("kickside.work:plugin"))) do
                if id == UNJOINED then found = true end
            end
            test.is_true(found)
            test.eq(assert(option(board, JOINED)).title, "Discovery fixture")
            test.is_nil(option(board, UNJOINED))
            local _, err = board.call("plan_schema", { declaration = { plugins = { { use = UNJOINED } } } })
            test.not_nil(err)
            test.eq(err:details().code, "plugin_not_admitted")
        end)

        test.it("sees policy removal and reinstallation without restart", function()
            local board = scoped.board(scoped.admin())
            restore = assert(registry.get(POLICY))
            local changes = assert(registry.snapshot()):changes()
            changes:delete(POLICY)
            assert(changes:apply())
            test.is_nil(option(board, JOINED))
            changes = assert(registry.snapshot()):changes()
            changes:create(restore)
            assert(changes:apply())
            restore = nil
            test.eq(assert(option(board, JOINED)).title, "Discovery fixture")
        end)

        test.it("records the Threads refusal when a projection worker is missing", function()
            local board = fixture.board()
            local plugin = "app:missing_worker_plugin"
            steps.call(board, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            steps.call(board, "direct", { target = "kickside.work.extensions:plugin_batch", input = { board_id = board.id } })
            local view = assert(option(board, plugin))
            test.eq(view.lifecycle.state, "failed")
            test.eq(view.lifecycle.error.kind, errors.NOT_FOUND)
        end)

        test.it("validates installed tool references without granting the board admin tool discovery", function()
            local board = scoped.board(scoped.admin())
            local plugin = "app:trait_plugin"
            local tool = "app:trait_plugin_write"
            local _, denied = board.call("declaration", { id = tool })
            test.not_nil(denied)
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
            steps.call(board, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            local installed = assert(option(board, plugin))
            test.is_true(installed.active)
            test.eq(installed.tools[2], tool)
        end)
    end)
end

return { run = test.run_cases(define) }
