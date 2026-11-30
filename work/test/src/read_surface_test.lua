-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test = require("test")
local clock = require("clock")
local scoped = require("scoped")
local steps = require("steps")
local fixture = require("fixture")
local database = require("database")
local registry = require("registry")
local authorization = require("authorization")
local function define()
    test.describe("board read surfaces", function()
        test.it("registers separate private schema, item and board readers without command dependencies", function()
            local policy = assert(registry.get("kickside.work.security:module_access"))
            for _, name in ipairs({ "schema", "items", "boards" }) do
                local id = "kickside.work.read:" .. name
                test.eq(assert(registry.get(id)).kind, "library.lua")
                for _, resource in ipairs(policy.data.policy.resources) do
                    test.is_true(resource ~= id, id .. " is internal to Work")
                end
            end
            for _, name in ipairs({ "reader", "transitions", "cross_board", "consumer_schema", "items", "schema", "boards" }) do
                local entries = assert(registry.find({ [".id"] = "kickside.work.read:" .. name }))
                for _, entry in ipairs(entries) do
                    test.is_true(name ~= "reader", "the combined reader is removed")
                    for _, imported in pairs(entry.data.imports or {}) do
                        test.is_nil(string.match(imported, "^kickside%.work%.command:"))
                    end
                end
            end
        end)

        test.it("stamps schema, key lookup, and item history at the same board position", function()
            local h = scoped.board(scoped.admin())
            local id = steps.create(h, "task")
            local point = assert(h.call("get", { item = { id = id } }))
            local keyed = assert(h.call("get", { item = { key = point.item.key }, min_seq = point.as_of }))
            local schema = assert(h.call("get_schema", {}))
            local history = assert(h.call("list_history", { item = { id = id }, min_seq = point.as_of }))
            for _, read in ipairs({ keyed, schema, history }) do
                test.eq(read.as_of, point.as_of)
                test.eq(read.generation, point.generation)
            end
            test.eq(keyed.item.id, id)
        end)

        test.it("reports a Component contract failure while admitting a search request", function()
            local h = scoped.board(scoped.admin())
            authorization.fail(h.id, authorization.ACCESS.WRITE, errors.UNAVAILABLE)
            local page, err = h.call("query", { where = { match = "search" } })
            authorization.clear(h.id)
            test.is_nil(page)
            test.eq(err:kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "contract_unavailable")
            test.not_nil(assert(h.call("query", {})))
        end)

        test.it("reports independent READ WRITE and ADMIN grants on board reads", function()
            local owner = scoped.admin()
            local h = scoped.board(owner)
            local item = steps.create(h, "task")
            for _, grant in ipairs({ { mask = 1, write = false, admin = false }, { mask = 3, write = true, admin = false },
                { mask = 9, write = false, admin = true }, { mask = 11, write = true, admin = true } }) do
                local member = scoped.member()
                assert(h.call("grant", { subject_id = member.id, mask = grant.mask }))
                local listed = member.http("GET", "/api/work/boards")
                test.eq(listed.status, 200)
                test.eq(#listed.body.data.boards, 1)
                local replies = {
                    listed.body.data.boards[1],
                    assert(member.call("get", { item = { id = item } }, h.id)),
                    assert(member.call("explain", {}, h.id)),
                }
                for _, result in ipairs(replies) do
                    test.not_nil(result.access)
                    test.eq(result.access.read, true)
                    test.eq(result.access.write, grant.write)
                    test.eq(result.access.admin, grant.admin)
                end
            end
        end)

        test.it("reports planner indexes and the unspent explain budget without scanning items", function()
            local h = scoped.board(scoped.admin())
            for i = 1, 3 do steps.create(h, "task", { estimate = i }) end
            local out = assert(h.call("explain", { where = { field = "estimate", op = "eq", value = 2 },
                order = { field = "estimate" }, budget = { rows = 1, deadline = clock.deadline(10000, time.now()).at } }))
            test.not_nil(out.plan.indexes)
            test.is_true(#out.plan.indexes > 0)
            local previous = ""
            for _, name in ipairs(out.plan.indexes) do
                test.eq(type(name), "string")
                test.is_true(name > previous)
                previous = name
            end
            test.eq(out.budget.rows_scanned, 0)
            test.eq(out.budget.rows_remaining, 1)
            test.is_true(out.budget.deadline_remaining_ms > 0)
            test.is_true(out.budget.deadline_remaining_ms <= 10000)
            test.is_nil(out.items)
            local deadline = clock.deadline(1000, time.now()).at
            out = assert(h.call("explain", { budget = { rows = 7, deadline = deadline } }))
            test.eq(out.budget.rows_remaining, 7)
            test.is_true(out.budget.deadline_remaining_ms <= 1000)
            local _, err = h.call("explain", { budget = { deadline = "2000-01-01T00:00:00Z" } })
            test.eq(err:kind(), errors.TIMEOUT)
            test.eq(err:details().code, "read_deadline")
        end)

        test.it("binds HTTP item keys to the board in the route", function()
            local admin, member = scoped.admin(), scoped.member()
            local a, b = scoped.board(admin), scoped.board(admin)
            assert(a.call("grant", { subject_id = member.id, mask = 1 }))
            assert(b.call("grant", { subject_id = member.id, mask = 1 }))
            local id = steps.create(b, "task")
            local key = assert(steps.get(b, id)).item.key
            local response = member.http("POST", "/" .. b.id .. "/get", { item = { key = key } })
            test.eq(response.status, 200)
            test.eq(response.body.data.item.id, id)
            local wrong = member.http("POST", "/" .. a.id .. "/get", { board_id = b.id, item = { key = key } })
            test.eq(wrong.status, 404)
        end)

        test.it("pages links in both directions and redacts unreadable peers", function()
            local admin, member = scoped.admin(), scoped.member()
            local a, b = scoped.board(admin), scoped.board(admin)
            assert(a.call("grant", { subject_id = member.id, mask = 1 }))
            local source, target = steps.create(a, "task"), steps.create(b, "task")
            steps.one(a, { op = "link", item = source, type = "blocks", target = { board = b.id, item = target } })
            local response = member.http("POST", "/" .. a.id .. "/list_links", { item = { id = source }, limit = 1 })
            test.eq(response.status, 200)
            local page = response.body.data
            test.eq(#page.links, 1)
            test.is_true(page.links[1].target.unavailable)
            test.is_nil(page.links[1].target.item)
            local included = assert(member.call("get", { item = { id = source }, include = { "links" } }, a.id))
            test.is_true(included.links[1].unavailable)
            test.is_nil(included.links[1].board)
            test.is_nil(included.links[1].item)
            assert(b.call("grant", { subject_id = member.id, mask = 1 }))
            local inward = assert(member.call("list_links", { item = { id = target }, direction = "inward" }, b.id))
            test.eq(inward.links[1].source.item, source)
            local all = assert(member.call("list_links", { target = { board = b.id, item = target } }, a.id))
            test.eq(all.links[1].source.item, source)
            local second = steps.create(a, "task")
            steps.one(a, { op = "link", item = second, type = "blocks", target = { board = b.id, item = target } })
            local first = assert(member.call("list_links", { target = { board = b.id, item = target }, limit = 1 }, a.id))
            test.not_nil(first.after)
            local next = assert(member.call("list_links", { target = { board = b.id, item = target }, after = first.after, limit = 1 }, a.id))
            test.eq(#next.links, 1)
            test.is_true(first.links[1].source.item ~= next.links[1].source.item)
            test.is_nil(next.after)
        end)

        test.it("continues an HTTP link page after its anchor link is removed", function()
            local admin, member = scoped.admin(), scoped.member()
            local a, b = scoped.board(admin), scoped.board(admin)
            assert(a.call("grant", { subject_id = member.id, mask = 1 }))
            local source = steps.create(a, "task")
            local hidden, remaining = steps.create(b, "task"), steps.create(a, "task")
            steps.one(a, { op = "link", item = source, type = "blocks", target = { board = b.id, item = hidden } })
            steps.one(a, { op = "link", item = source, type = "blocks", target = { item = remaining } })
            local path = "/" .. a.id .. "/list_links"
            local first = member.http("POST", path, { item = { id = source }, limit = 1 })
            test.eq(first.status, 200)
            test.is_true(first.body.data.links[1].target.unavailable)
            local after = first.body.data.after
            test.not_nil(after)
            steps.one(a, { op = "unlink", item = source, type = "blocks", target = { board = b.id, item = hidden } })
            local next_page = member.http("POST", path, { item = { id = source }, limit = 1, after = after })
            test.eq(next_page.status, 200)
            test.eq(#next_page.body.data.links, 1)
            test.eq(next_page.body.data.links[1].target.item, remaining)
            test.is_nil(next_page.body.data.after)
        end)

        test.it("continues every link selector after its anchor link is removed", function()
            local board = scoped.board(scoped.admin())
            local source, target = steps.create(board, "task"), steps.create(board, "task")
            local outbound, inbound = steps.create(board, "task"), steps.create(board, "task")
            steps.one(board, { op = "link", item = source, type = "blocks", target = { item = target } })
            steps.one(board, { op = "link", item = inbound, type = "blocks", target = { item = source } })
            steps.one(board, { op = "link", item = source, type = "blocks", target = { item = outbound } })
            steps.one(board, { op = "link", item = inbound, type = "blocks", target = { item = target } })

            local selectors = {
                { item = { id = source }, direction = "outward", remaining = { { source, outbound } } },
                { item = { id = target }, direction = "inward", remaining = { { inbound, target } } },
                { item = { id = source }, direction = "both", remaining = { { inbound, source }, { source, outbound } } },
                { target = { board = board.id, item = target }, remaining = { { inbound, target } } },
            }
            local cursors: { string } = {}
            for i, selector in ipairs(selectors) do
                local page = assert(board.call("list_links", { item = selector.item, target = selector.target,
                    direction = selector.direction, limit = 1 }))
                test.eq(#page.links, 1)
                test.eq(page.links[1].source.item, source)
                test.eq(page.links[1].target.item, target)
                test.not_nil(page.after)
                cursors[i] = page.after
            end

            local removed = steps.one(board, { op = "unlink", item = source, type = "blocks", target = { item = target } })
            test.eq(removed.status, "applied")
            for i, selector in ipairs(selectors) do
                local page = assert(board.call("list_links", { item = selector.item, target = selector.target,
                    direction = selector.direction, after = cursors[i], limit = 2 }))
                test.eq(#page.links, #selector.remaining)
                for j, endpoints in ipairs(selector.remaining) do
                    test.eq(page.links[j].source.item, endpoints[1])
                    test.eq(page.links[j].target.item, endpoints[2])
                end
                test.is_nil(page.after)
            end
        end)

        test.it("continues links with equal sequences in total order across directions", function()
            local admin = scoped.admin()
            local a, b = scoped.board(admin), scoped.board(admin)
            local item, other = steps.create(a, "task"), steps.create(b, "task")
            local peer = steps.create(a, "task")
            steps.one(a, { op = "link", item = item, type = "blocks", target = { item = peer } })
            steps.one(a, { op = "link", item = peer, type = "blocks", target = { item = item } })
            steps.one(b, { op = "link", item = other, type = "blocks", target = { board = a.id, item = item } })
            local db = assert(database.open())
            assert(db:execute("UPDATE kickside_work_link SET seq = 1 WHERE from_id IN ($1, $2, $3)", { item, other, peer }))
            db:release()
            local expected = { item, peer }
            table.sort(expected)
            table.insert(expected, b.id < a.id and 1 or 3, other)
            local after: string? = nil
            for i, source in ipairs(expected) do
                local page = assert(a.call("list_links", { item = { id = item }, limit = 1, after = after }))
                test.eq(#page.links, 1)
                test.eq(page.links[1].source.item, source)
                test.eq(page.after ~= nil, i < #expected)
                after = page.after
                if i == 1 then
                    local _, err = a.call("list_links", { item = { id = peer }, limit = 1, after = after })
                    test.eq(err:kind(), errors.INVALID)
                end
            end
            local _, err = a.call("list_links", { item = { id = item }, after = "1" })
            test.eq(err:kind(), errors.INVALID)
        end)

        test.it("pages durable comments and enforces board READ", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            local item = steps.create(h, "task")
            for i = 1, 3 do steps.one(h, { op = "comment", item = item, body = "Comment " .. i }) end
            local denied = member.http("POST", "/" .. h.id .. "/list_comments", { item = { id = item } })
            test.eq(denied.status, 403)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local first = assert(member.call("list_comments", { item = { id = item }, limit = 2 }, h.id))
            test.eq(#first.comments, 2)
            test.not_nil(first.after)
            local next = assert(member.call("list_comments", { item = { id = item }, limit = 2, after = first.after }, h.id))
            test.eq(#next.comments, 1)
            test.is_nil(next.after)
            test.is_true(first.comments[1].id ~= next.comments[1].id)
        end)

        test.it("continues a comment page after its anchor comment is deleted", function()
            local board = fixture.board()
            local item = steps.create(board, "task")
            local oldest = steps.one(board, { op = "comment", item = item, body = "First" }).comment
            local remaining = steps.one(board, { op = "comment", item = item, body = "Second" }).comment
            local page = assert(board.call("list_comments", { item = { id = item }, limit = 1 }))
            test.eq(page.comments[1].id, oldest)
            test.not_nil(page.after)
            test.eq(steps.one(board, { op = "comment", item = item, comment = oldest, delete = true }).status, "applied")
            local next_page = assert(board.call("list_comments", { item = { id = item }, limit = 1, after = page.after }))
            test.eq(#next_page.comments, 1)
            test.eq(next_page.comments[1].id, remaining)
        end)

        test.it("orders equal comment timestamps by id and rejects a malformed continuation", function()
            local board = fixture.board()
            local item = steps.create(board, "task")
            local ops: { steps.Map } = {}
            for i = 1, 3 do ops[i] = { op = "comment", item = item, body = tostring(i) } end
            local result = assert(steps.apply(board, ops, { mode = "atomic" }))
            local ids: { string } = {}
            for _, outcome in ipairs(result.outcomes) do ids[#ids + 1] = outcome.comment end
            table.sort(ids)
            local comments = steps.call(board, "list_comments", { item = { id = item } }).comments
            test.eq(#comments, 3)
            test.eq(comments[1].created_at, comments[2].created_at)
            test.eq(comments[2].created_at, comments[3].created_at)
            local cursor: string? = nil
            for i, id in ipairs(ids) do
                local page = assert(board.call("list_comments", { item = { id = item }, limit = 1, after = cursor }))
                test.eq(#page.comments, 1)
                test.eq(page.comments[1].id, id)
                test.eq(page.after ~= nil, i < #ids)
                cursor = page.after
            end
            local _, err = board.call("list_comments", { item = { id = item }, after = "1" })
            test.eq(err:kind(), errors.INVALID)
        end)

        test.it("explains an admitted compiled query as a reader without stored values", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            steps.create(h, "task", { estimate = 77 })
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            local response = member.http("POST", "/" .. h.id .. "/explain", { where = { field = "estimate", op = "gte", value = 4 } })
            test.eq(response.status, 200)
            local plan = response.body.data
            test.not_nil(plan.plan.statement)
            test.not_nil(plan.scopes)
            test.is_nil(plan.items)
            test.is_nil(plan.values)
            test.is_true(plan.visibility.life)
            local _, err = scoped.outsider().call("explain", {}, h.id)
            test.not_nil(err)
        end)
    end)
end
return { run = test.run_cases(define) }
