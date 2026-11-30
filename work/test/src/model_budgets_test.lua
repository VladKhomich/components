-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local limits = require("limits")

type Map = steps.Map

local function define()
    test.describe("bounded reads", function()
        test.it("refuses an event whose dependency fan-out exceeds 5000 items before append", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            local task = declaration.item_types[3]
            task.fields[#task.fields + 1] = "largest_estimate"
            local fields = declaration.fields :: { Map }
            fields[#fields + 1] = { code = "largest_estimate", type = "rollup", form = "int", of = "children", fn = "max", field = "estimate",
                where = { children = true, q = "some", where = { children = true, q = "some" } } }
            local h = fixture.board({ declaration = declaration })
            local left, right = steps.create(h, "task"), steps.create(h, "task")
            local branches: { Map } = {}
            for i = 1, 50 do branches[i] = { op = "create", type = "task", parent = i <= 25 and left or right } end
            local parents = steps.apply_batches(h, branches)
            local leaves: { Map } = {}
            for i = 1, 4949 do
                leaves[i] = { op = "create", type = "task", parent = parents[(i - 1) // 99 + 1].item }
            end
            steps.apply_batches(h, leaves)

            -- Linking the roots would touch both trees in one event.
            local before = assert(h.call("get_schema", {})).as_of :: integer
            local result = steps.one(h, { op = "link", item = left, type = "blocks", target = { item = right } })
            test.eq(result.status, "invalid")
            test.eq(result.findings[1].code, "event_fanout_limit")
            test.eq(#assert(h.call("list_links", { item = { id = left } })).links, 0)
            test.eq(assert(h.call("get_schema", {})).as_of, before)
        end)
        test.it("continues a sparse filtered scan from its last examined visible item", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[1].index = "key"
            local h = fixture.board({ declaration = declaration })
            local ids = {}
            for i = 1, 5 do
                ids[i] = steps.create(h, "task", { estimate = i, title = i == 5 and "find the needle here" or "ordinary" })
            end
            local after, found, pages = nil, {}, 0
            repeat
                local page = assert(h.call("query", { where = { field = "title", op = "contains", value = "needle" },
                    order = { field = "estimate" }, limit = 200, budget = { rows = 2 }, after = after }))
                for _, item in ipairs(page.items) do found[#found + 1] = item.id end
                pages = pages + 1
                if pages == 1 then test.is_true(page.incomplete); test.eq(#page.items, 0) end
                after = page.after
                test.is_true(pages <= 3)
            until not after
            test.eq(pages, 3)
            test.eq(#found, 1)
            test.eq(found[1], ids[5])
        end)
        test.it("marks a count as estimated when its scan budget ends", function()
            local h = fixture.board()
            for i = 1, 5 do steps.create(h, "task", { estimate = i }) end
            local result = assert(h.call("count", { where = { field = "estimate", op = "gt", value = 0 }, budget = { rows = 2 } }))
            test.eq(result.total, 2)
            test.is_true(result.estimated)
            test.is_true(result.incomplete)
        end)
        test.it("withholds group counts when their complete population exceeds the scan allowance", function()
            local h = fixture.board()
            for i = 1, 5 do steps.create(h, "task", { estimate = i }) end
            local page = assert(h.call("query", { group_by = "estimate", budget = { rows = 2 } }))
            test.is_true(page.incomplete)
            test.is_true(page.group_limited)
            test.is_nil(page.groups)
            test.not_nil(page.after)
        end)
        test.it("honors an earlier caller deadline and rejects a malformed deadline", function()
            local h = fixture.board()
            steps.create(h, "task")
            local page = assert(h.call("query", { budget = { deadline = "2000-01-01T00:00:00Z" } }))
            test.eq(#page.items, 0)
            test.is_true(page.incomplete)
            local counted = assert(h.call("count", { budget = { deadline = "2000-01-01T00:00:00Z" } }))
            test.eq(counted.total, 0)
            test.is_true(counted.incomplete)
            test.is_true(counted.estimated)
            local _, err = h.call("query", { budget = { deadline = "invalid" } })
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "invalid_read_budget")
        end)
        test.it("shares a scan allowance across boards and resumes the unvisited board", function()
            local a, b = fixture.board(), fixture.board()
            assert(b.call("grant", { subject_id = a.actor:id(), mask = 1 }))
            for _ = 1, 3 do steps.create(a, "task"); steps.create(b, "task") end
            local cursor, found, pages = nil, {}, 0
            repeat
                local page = assert(a.call("query", { boards = { a.id, b.id }, limit = 200, budget = { rows = 2 }, cross_after = cursor }))
                test.is_true(#page.items <= 2)
                for _, item in ipairs(page.items) do test.is_nil(found[item.id]); found[item.id] = true end
                cursor = page.cross_after
                pages = pages + 1
                test.is_true(pages <= 5)
            until not cursor
            local n = 0
            for _ in pairs(found) do n = n + 1 end
            test.eq(n, 6)
        end)
        test.it("carries the remaining scan allowance into a later board", function()
            local a, b = fixture.board(), fixture.board()
            assert(b.call("grant", { subject_id = a.actor:id(), mask = 1 }))
            local first, second = a, b
            if first.id > second.id then first, second = second, first end
            steps.create(first, "task")
            for _ = 1, 3 do steps.create(second, "task") end
            local page = assert(a.call("query", { boards = { a.id, b.id }, limit = 200, budget = { rows = 2 } }))
            test.eq(#page.items, 2)
            test.is_true(page.incomplete)
            test.not_nil(page.cross_after)
        end)
        test.it("sets a longer read allowance in the functional harness", function()
            local h = fixture.board({ policy = "app:read_budget_fixture_calls" })
            local result, err = h.executor:call("app:read_budget_probe", { elapsed_ms = 2500 })
            test.is_nil(err, tostring(err))
            test.not_nil(result)
        end)
        test.it("enforces an explicit production read budget without waiting on wall time", function()
            local h = fixture.board({ policy = "app:read_budget_fixture_calls" })
            test.eq(limits.DEFINITIONS.read_deadline_ms.default, 2000)
            assert(h.call("set_setting", { namespace = "kickside.work", key = "read_deadline_ms", value = 2000 }).success)
            local result, err = h.executor:call("app:read_budget_probe", { elapsed_ms = 2000 })
            assert(h.call("unset_setting", { namespace = "kickside.work", key = "read_deadline_ms" }).success)
            test.is_nil(result)
            test.not_nil(err)
            test.eq(err:kind(), errors.TIMEOUT)
            test.eq(err:details().code, "read_deadline")
        end)
        test.it("honors a shorter caller budget at its exact deadline", function()
            local h = fixture.board({ policy = "app:read_budget_fixture_calls" })
            local result, err = h.executor:call("app:read_budget_probe", { elapsed_ms = 1000, caller_ms = 1000 })
            test.is_nil(result)
            test.not_nil(err)
            test.eq(err:kind(), errors.TIMEOUT)
            test.eq(err:details().code, "read_deadline")
        end)
        test.it("propagates a caller deadline through point history feed and related reads", function()
            local h = fixture.board()
            local id = steps.create(h, "task")
            for _, method in ipairs({ "get", "list_history", "list_changes", "list_links", "list_comments", "list_stage_runs", "get_time_in_state", "get_schema" }) do
                local request = { budget = { deadline = "2000-01-01T00:00:00Z" } }
                if method ~= "list_changes" and method ~= "get_schema" then request.item = { id = id } end
                local _, err = h.call(method, request)
                test.not_nil(err, method)
                test.eq(err:kind(), errors.TIMEOUT, method)
                test.eq(err:details().code, "read_deadline", method)
            end
        end)
    end)
end
return { run = test.run_cases(define) }
