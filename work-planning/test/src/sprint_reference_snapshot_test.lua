-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local funcs = require("funcs")
local registry = require("registry")
local security = require("security")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local FIXTURE = "test.planning_snapshot:board"
local PLANNING = "kickside.work.planning:planning"

local function subject()
    local admin = scoped.admin()
    local board = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "kickside.work.planning:pack")
    steps.ready(board)
    local sprint = steps.create(board, "sprint", { planning_name = "Period", planning_start = "2026-11-01", planning_end = "2026-11-14" })
    local item = steps.create(board, "issue", { planning_sprint = { board = board.id, item = sprint } })
    return { admin = admin, board = board, sprint = sprint, item = item }
end

local function call(provider, subject, function_id, input, edit_after)
    local scope = subject.admin.scope:with(assert(security.policy("test.planning_snapshot:dispatch")))
        :with(assert(security.policy("app:caller_only")))
    return funcs.new():with_actor(subject.admin.actor):with_scope(scope):with_context({
        planning_board_provider = provider,
        planning_edit_after = edit_after,
        planning_interleaved_sprint = subject.sprint,
    }):call(function_id, input)
end

return { run = test.run_cases(function()
    test.describe("Planning sprint reference snapshots", function()
        local provider, reference, capacity, limited
        test.before_all(function()
            reference, capacity, limited = subject(), subject(), subject()
            steps.create(limited.board, "issue", { planning_sprint = { board = limited.board.id, item = limited.sprint } })
            local result = steps.call(limited.board, "contract_request", { contract = PLANNING, method = "set_capacity",
                value = { board_id = limited.board.id, sprint_id = limited.sprint, expected_version = 0, unit = "points",
                    rows = { { person = limited.admin.id, amount = 8 } } },
            })
            test.eq(result.version, 1)
            for _, id in ipairs(assert(contract.get("kickside.work:board")):implementations()) do
                if id ~= FIXTURE then
                    assert(provider == nil, "expected one installed Work board provider")
                    provider = id
                end
            end
            assert(provider, "missing installed Work board provider")

            -- This suite runs in its own runtime. Select the fixture after seeding both boards.
            local binding = assert(registry.get(FIXTURE))
            binding.data.contracts[1].default = true
            local changes = assert(registry.snapshot()):changes()
            changes:update(binding)
            assert(changes:apply())
        end)

        test.it("refuses to resolve across a committed sprint date change", function()
            local result, err = call(provider, reference, "app:planning_capability", { method = "resolve",
                request = { board_id = reference.board.id, item = reference.item, work_date = "2026-11-10" } }, "plugin_context")
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_snapshot_stale")
        end)

        test.it("refuses capacity replacement when its admitted sprint stamp is stale", function()
            local result, err = call(provider, capacity, "app:work_call", { op = "contract_request", request = {
                contract = PLANNING, method = "set_capacity",
                value = { board_id = capacity.board.id, sprint_id = capacity.sprint, expected_version = 0, unit = "points",
                    rows = { { person = capacity.admin.id, amount = 8 } } },
            } }, "get")
            test.is_nil(result)
            test.eq(assert(err):details().code, "planning_snapshot_stale")
            local read, read_err = call(provider, capacity, "app:work_call", { op = "contract_request", request = {
                contract = PLANNING, method = "check_capacity",
                value = { board_id = capacity.board.id, sprint_id = capacity.sprint },
            } })
            assert(read, steps.detail(read_err))
            test.is_nil(read.version)
        end)

        test.it("reports incomplete capacity when the public Work query exhausts its row budget", function()
            local result, err = call(provider, limited, "app:work_call", { op = "contract_request", request = {
                contract = PLANNING, method = "check_capacity",
                value = { board_id = limited.board.id, sprint_id = limited.sprint },
            } })
            assert(result, steps.detail(err))
            test.is_true(result.incomplete)
        end)
    end)
end) }
