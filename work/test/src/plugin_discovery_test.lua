-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local fixture = require("fixture")
local funcs = require("funcs")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local JOINED = "app:discovery_plugin"
local UNJOINED = "app:unjoined_plugin"
local POLICY = "app:discovery_plugin_open"
local JOB = "kickside.work.jobs:plugins_batch"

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
        local job: registry.Entry?
        test.after_each(function()
            if job then
                local changes = assert(registry.snapshot()):changes()
                changes:update(job)
                assert(changes:apply())
                job = nil
            end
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

        test.it("offers admitted plugins and field types before the first schema", function()
            local board = fixture.board({ bare = true })
            local session = scoped.admin()
            steps.call(board, "grant", { subject_id = session.id, mask = 15 })
            local options = assert(session.call("schema_options", {}, board.id))
            test.eq(options.generation, 0)
            test.is_true(#options.field_types > 0)
            local titles: { [string]: string } = {}
            for _, plugin in ipairs(options.plugins) do titles[plugin.plugin] = plugin.title end
            test.eq(titles[JOINED], "Discovery fixture")
            test.is_nil(titles[UNJOINED])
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

        test.it("uses declared access and leaves missing tools to invocation", function()
            local board = fixture.board()
            local activation = { declaration = { plugins = { { use = JOINED } } } }
            steps.call(board, "apply_schema", activation)
            local function tools(builder: string, context: steps.Map): steps.Map
                local output, err = board.executor:call("kickside.work.traits:" .. builder, "", context)
                assert(not err, steps.detail(err))
                local declared: steps.Map = {}
                for _, entry in ipairs(output.tools) do declared[entry.id] = true end
                return declared
            end
            local members = tools("build_work", { board_id = board.id })
            local readers = tools("build_readonly", { board_id = board.id })
            test.is_true(members["app:trait_plugin_read"])
            test.is_true(members["app:trait_plugin_write"])
            test.is_true(readers["app:trait_plugin_read"])
            test.is_nil(readers["app:trait_plugin_write"])
            test.is_true(readers["app:unshipped_discovery_tool"])
            test.is_nil(next(tools("build_work", {})))
            local _, err = funcs.call("app:unshipped_discovery_tool", {})
            test.not_nil(err)
            test.eq(err:kind(), errors.NOT_FOUND)
        end)

        test.it("returns a plugin's configuration refusal without committing a change", function()
            local board = fixture.board()
            steps.call(board, "apply_schema", { declaration = { plugins = { { use = JOINED } } } })
            local before = steps.call(board, "plugin_context", { plugin = JOINED })
            local _, err = board.call("configure_plugin", { plugin = JOINED, config = { mode = "forbidden" } })
            test.not_nil(err)
            test.eq(err:details().code, "discovery_mode_invalid")
            test.eq(steps.call(board, "plugin_context", { plugin = JOINED }).as_of, before.as_of)
        end)

        test.it("records the Threads refusal when a projection worker is missing", function()
            local board = scoped.board(scoped.admin("app:discovery_job_call"))
            local plugin = "app:missing_worker_plugin"
            job = assert(registry.get(JOB))
            local bare = assert(registry.get(JOB))
            bare.data.security.groups = nil
            local changes = assert(registry.snapshot()):changes()
            changes:update(bare)
            assert(changes:apply())

            steps.call(board, "apply_schema", { declaration = { plugins = { { use = plugin } } } })
            steps.call(board, "direct", { target = JOB, input = { board_id = board.id } })
            local refused = assert(option(board, plugin)).lifecycle
            test.eq(refused.state, "failed")
            test.eq(refused.error.code, "plugin_not_admitted")

            changes = assert(registry.snapshot()):changes()
            changes:update(job)
            assert(changes:apply())
            job = nil
            steps.call(board, "configure_plugin", { plugin = plugin })
            steps.call(board, "direct", { target = JOB, input = { board_id = board.id } })
            local rejected = assert(option(board, plugin)).lifecycle
            test.eq(rejected.state, "failed")
            test.eq(rejected.error.kind, errors.NOT_FOUND, rejected.error.message)
        end)
    end)
end

return { run = test.run_cases(define) }
