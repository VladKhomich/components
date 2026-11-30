-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local actors = require("actors")
local admission = require("admission")
local scoped = require("scoped")
local fixture = require("fixture")
local steps = require("steps")
local directory_probe = require("directory_probe")
local component = require("component")

local function define()
    test.describe("cross-board query", function()
        test.it("links from a higher board head to a lower target head in atomic and independent commands", function()
            local owner = scoped.admin()
            for _, mode in ipairs({ "atomic", "independent" }) do
                local source, target = scoped.board(owner), scoped.board(owner)
                local from, to = steps.create(source, "task"), steps.create(target, "task")
                for i = 1, 4 do steps.one(source, { op = "comment", item = from, body = "Source advance " .. i }) end
                local source_events, target_events = steps.events(source), steps.events(target)
                test.is_true(source_events[#source_events].seq > target_events[#target_events].seq)
                local out = assert(steps.apply(source, { { op = "link", item = from, type = "blocks", target = { board = target.id, item = to } } }, { mode = mode }))
                test.is_true(out.applied)
                test.eq(out.outcomes[1].status, "applied")
                local links = assert(target.call("list_links", { item = { id = to }, direction = "inward" }))
                test.eq(#links.links, 1)
                test.eq(links.links[1].source.item, from)
                test.eq(links.links[1].source.board, source.id)
            end
        end)

        test.it("merges keyset pages with ties and nulls in both directions", function()
            local admin, member = scoped.admin(), scoped.member()
            local a, b = scoped.board(admin), scoped.board(admin)
            for _, h in ipairs({ a, b }) do
                assert(h.call("grant", { subject_id = member.id, mask = 1 }))
                for _, value in ipairs({ 1, 3, 3, 5 }) do steps.create(h, "task", { estimate = value }) end
                steps.create(h, "task")
            end
            for _, direction in ipairs({ "asc", "desc" }) do
                local cursor = nil
                local seen: { [string]: boolean } = {}
                local count, previous, previous_board, previous_id = 0, nil, "", ""
                local empty = false
                repeat
                    local response = member.http("POST", "/" .. a.id .. "/query", { boards = { b.id, a.id }, order = { field = "estimate", dir = direction }, limit = 3, cross_after = cursor })
                    test.eq(response.status, 200, tostring(response.body.message))
                    local data = response.body.data
                    for _, item in ipairs(data.items) do
                        test.is_false(seen[item.id] == true)
                        seen[item.id], count = true, count + 1
                        local value = item.values.estimate
                        if value == nil then empty = true else
                            test.is_false(empty)
                            if previous ~= nil then test.is_true(direction == "asc" and value >= previous or direction == "desc" and value <= previous) end
                            if value == previous then
                                test.is_true(item.board_id > previous_board or item.board_id == previous_board and item.id > previous_id)
                            end
                        end
                        previous, previous_board, previous_id = value, item.board_id, item.id
                    end
                    cursor = data.cross_after
                until cursor == nil
                test.eq(count, 10)
            end
            local readable = member.http("POST", "/" .. a.id .. "/query", { boards = "readable", order = { field = "estimate" } })
            test.eq(readable.status, 200)
            test.eq(#readable.body.data.items, 10)
        end)

        local function tied_ids(board: fixture.Handle): { string }
            local creates: { steps.Map } = {
                { op = "create", type = "task", values = { estimate = 1 } },
                { op = "create", type = "task", values = { estimate = 1 } },
            }
            local ids: { string } = {}
            for _, outcome in ipairs(steps.apply_batches(board, creates)) do
                ids[#ids + 1] = outcome.item :: string
            end
            table.sort(ids)
            return ids
        end

        test.it("merges tied item IDs in byte order across boards", function()
            local owner = scoped.admin()
            local a, b = scoped.board(owner), scoped.board(owner)
            if a.id > b.id then a, b = b, a end
            local ids = tied_ids(a)
            local last = steps.create(b, "task", { estimate = 1 })
            local cursor = nil
            for _, id in ipairs({ ids[1], ids[2], last }) do
                local response = owner.http("POST", "/" .. a.id .. "/query", {
                    boards = { b.id, a.id }, order = { field = "estimate" }, limit = 1, cross_after = cursor,
                })
                test.eq(response.status, 200, tostring(response.body.message))
                test.eq(#response.body.data.items, 1)
                test.eq(response.body.data.items[1].id, id)
                cursor = response.body.data.cross_after
            end
            test.is_nil(cursor)
        end)

        test.it("resumes board query pages within equal sort keys", function()
            local board = fixture.board()
            local ids = tied_ids(board)
            for _, direction in ipairs({ "asc", "desc" }) do
                local after = nil
                for _, id in ipairs(ids) do
                    local page = assert(board.call("query", {
                        order = { field = "estimate", dir = direction }, limit = 1, after = after,
                    }))
                    test.eq(#page.items, 1)
                    test.eq(page.items[1].id, id)
                    after = page.after
                end
                test.is_nil(after)
            end
        end)

        test.it("resumes change feed ties in byte order", function()
            local board = fixture.board()
            local root = steps.create(board, "task")
            local destination = steps.create(board, "task")
            local first_child = steps.create(board, "task", nil, root)
            local second_child = steps.create(board, "task", nil, root)
            local cursor = steps.call(board, "list_changes", {}).next
            local moved = steps.one(board, { op = "parent", item = root, parent = destination })
            test.eq(moved.status, "applied")
            local ids = { root, first_child, second_child }
            table.sort(ids)
            for i, id in ipairs(ids) do
                local page = steps.call(board, "list_changes", { cursor = cursor, limit = 1 })
                test.eq(#page.items, 1)
                test.eq(page.items[1].item_id, id)
                test.eq(page.has_more, i < #ids)
                cursor = page.next
            end
        end)

        test.it("rejects 51 boards, unreadable boards and incompatible forms", function()
            local admin, member = scoped.admin(), scoped.member()
            local a = scoped.board(admin)
            assert(a.call("grant", { subject_id = member.id, mask = 1 }))
            local ids: { string } = {}
            for i = 1, 51 do ids[i] = tostring(i) end
            local cap = member.http("POST", "/" .. a.id .. "/query", { boards = ids })
            test.eq(cap.status, 400)
            test.eq(cap.body.details.cap, 50)
            local b = scoped.board(admin)
            test.eq(member.http("POST", "/" .. a.id .. "/query", { boards = { a.id, b.id } }).status, 403)
            local d = fixture.declaration(fixture.fresh_prefix())
            d.fields[2] = { code = "estimate", form = "time", index = "key" }
            local c = scoped.board(admin, d)
            local mismatch = admin.http("POST", "/" .. a.id .. "/query", { boards = { a.id, c.id }, order = { field = "estimate" } })
            test.eq(mismatch.status, 400)
            test.eq(#mismatch.body.details.boards, 2)
            local decimals = {}
            for _, scale in ipairs({ 2, 3 }) do
                local own = fixture.declaration(fixture.fresh_prefix())
                own.fields[2] = { code = "estimate", form = "dec", index = "number", config = { scale = scale } }
                decimals[#decimals + 1] = scoped.board(admin, own).id
            end
            mismatch = admin.http("POST", "/" .. a.id .. "/query", { boards = decimals, order = { field = "estimate" } })
            test.eq(mismatch.status, 400)
            test.eq(#mismatch.body.details.boards, 2)
        end)
        test.it("reads all 50 boards through HTTP within a 50-candidate budget", function()
            local admin, member = scoped.admin(), scoped.member()
            local first
            for i = 1, 50 do
                local d = fixture.declaration(fixture.fresh_prefix())
                if i % 2 == 0 then
                    d.fields[#d.fields + 1] = { code = "level", form = "text", index = "key" }
                    d.item_types[3].fields[#d.item_types[3].fields + 1] = "level"
                    d.visibility = { field = "level", levels = { { id = "internal", holders = { { group = "app.security:work_admin" } } } } }
                end
                local h = scoped.board(admin, d)
                first = first or h.id
                assert(h.call("grant", { subject_id = member.id, mask = 1 }))
                steps.create(h, "task", { estimate = i })
                if i % 2 == 0 then steps.create(h, "task", { level = "internal", estimate = i }) end
            end
            local function read(rows: integer)
                local calls = directory_probe.calls(member.id)
                local response = member.http("POST", "/" .. first .. "/query", {
                    boards = "readable", order = { field = "estimate" }, limit = 100, budget = { rows = rows },
                })
                test.eq(directory_probe.calls(member.id) - calls, 1)
                test.eq(response.status, 200, tostring(response.body.message))
                return response.body.data
            end
            local partial = read(49)
            test.is_true(partial.incomplete)
            test.not_nil(partial.cross_after)
            test.is_true(#partial.items <= 49)

            local complete = read(50)
            test.is_false(complete.incomplete)
            test.is_nil(complete.cross_after)
            test.eq(#complete.items, 50)
            for estimate, item in ipairs(complete.items) do test.eq(item.values.estimate, estimate) end
        end)

        test.it("refreshes groups per request and keeps ADMIN local to each board", function()
            local owner, reader = scoped.admin(), scoped.admin()
            local boards = {}
            for i = 1, 2 do
                local d = fixture.declaration(fixture.fresh_prefix())
                d.fields[#d.fields + 1] = { code = "level", form = "text", index = "key" }
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "level"
                d.visibility = { field = "level", bypass = "admin", levels = {
                    { id = "internal", holders = { { group = "app.security:work_admin" } } },
                } }
                local h = scoped.board(owner, d)
                assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
                steps.create(h, "task", { level = "internal" })
                boards[i] = h
            end
            table.sort(boards, function(a, b) return a.id < b.id end)
            local function read(): scoped.Reply
                local calls = directory_probe.calls(reader.id)
                local response = reader.http("POST", "/" .. boards[1].id .. "/query", { boards = { boards[1].id, boards[2].id } })
                test.eq(response.status, 200, tostring(response.body.message))
                test.eq(directory_probe.calls(reader.id) - calls, 1)
                return response
            end
            test.eq(#read().body.data.items, 2)
            actors.set_groups(reader.id, { actors.MEMBERS })
            test.eq(#read().body.data.items, 0)
            assert(boards[1].call("grant", { subject_id = reader.id, mask = component.ACCESS.READ + component.ACCESS.ADMIN }))
            local response = read()
            test.eq(#response.body.data.items, 1)
            test.eq(response.body.data.items[1].board_id, boards[1].id)
        end)

        test.it("validates holder groups declared by later boards", function()
            local owner = scoped.admin()
            local boards = {}
            for i = 1, 2 do
                local d = fixture.declaration(fixture.fresh_prefix())
                d.fields[#d.fields + 1] = { code = "level", form = "text", index = "key" }
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "level"
                d.visibility = { field = "level", levels = {
                    { id = "internal", holders = { { group = "app.security:work_admin" } } },
                } }
                boards[i] = scoped.board(owner, d)
            end
            table.sort(boards, function(a, b) return a.id < b.id end)
            assert(boards[2].call("apply_schema", { declaration = { visibility = { field = "level", levels = {
                { id = "internal", holders = { { group = "app.security:missing_group" } } },
            } } } }))
            local response = owner.http("POST", "/" .. boards[1].id .. "/query", { boards = { boards[1].id, boards[2].id } })
            test.eq(response.status, 404)
            test.is_nil(response.body.data)
        end)

        test.it("refuses a digest change during principal resolution on both read paths", function()
            local owner, reader = scoped.admin(), scoped.member()
            for _, cross in ipairs({ false, true }) do
                local d = fixture.declaration(fixture.fresh_prefix())
                d.fields[#d.fields + 1] = { code = "level", form = "text", index = "key" }
                d.item_types[3].fields[#d.item_types[3].fields + 1] = "level"
                d.visibility = { field = "level", levels = {
                    { id = "internal", holders = { { group = "app.security:work_admin" } } },
                } }
                local h = scoped.board(owner, d)
                assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
                admission.arm(h.id, reader.id, 8)
                local pending = assert(reader.async_call("query", cross and { boards = { h.id } } or {}, h.id))
                steps.wait_for("query schema admission", function(): boolean return admission.arrived(h.id) end)
                steps.call(h, "apply_schema", { declaration = { fields = {
                    { code = "title", form = "text", track = true, title = "Changed during admission" },
                } } })
                local result, err = admission.finish(h.id, pending)
                test.is_nil(result)
                test.eq(assert(err):kind(), errors.UNAVAILABLE)
                test.eq(err:details().code, "access_projection_changed")
            end
        end)

        test.it("caps the actor-scoped readable listing at 50 work boards", function()
            local admin, member = scoped.admin(), scoped.member()
            local first = nil
            for _ = 1, 51 do
                local h = scoped.board(admin)
                first = first or h.id
                assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            end
            local response = member.http("POST", "/" .. first .. "/query", { boards = "readable" })
            test.eq(response.status, 400)
            test.eq(response.body.details.cap, 50)
        end)
    end)
end
return { run = test.run_cases(define) }
