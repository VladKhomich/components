-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local fixture = require("fixture")
local steps = require("steps")
local sql = require("sql")
local json = require("json")
local process = require("process")
local reindex = require("reindex")
type Map = steps.Map

local function rebuild_patch(h: fixture.Handle, kind: string): Map
    if kind == "reindex" then
        return { fields = { { code = "title", form = "text", index = "key", track = true } } }
    end
    local task = fixture.declaration(h.prefix).item_types[3]
    table.insert(task.fields, "child_count")
    return { fields = { { code = "child_count", type = "rollup", form = "int", of = "children", fn = "count" } },
        item_types = { task } }
end

local function define()
    test.describe("board realtime", function()
        test.after_each(function() reindex.release() end)
        test.it("sets up the shared wait's notice listener before reading committed state", function()
            local h = scoped.board(scoped.admin())
            steps.call(h, "update", { title = "Already committed" })
            steps.wait_for_meta(h.id, "the projection to publish the committed board title", function()
                return steps.call(h, "get_meta", {}).meta.title == "Already committed"
            end)
            local reads = 0
            steps.wait_for("the committed board title", function()
                reads = reads + 1
                local pid = assert(process.pid())
                test.eq(process.registry.lookup("work.fixture.realtime", process.registry.LOCAL), pid)
                return steps.call(h, "get_meta", {}).meta.title == "Already committed"
            end)
            test.eq(reads, 1)
        end)
        test.it("reads committed board metadata before waiting for another notice", function()
            local h = scoped.board(scoped.admin())
            local changed = steps.call(h, "update", { title = "Committed before subscribing" })
            test.eq(changed.board_id, h.id)
            steps.wait_for_meta(h.id, "publication of the new title", function()
                return steps.call(h, "get_meta", {}).meta.title == "Committed before subscribing"
            end)
            local reads = 0
            steps.wait_for_meta(h.id, "a committed title", function()
                reads = reads + 1
                return steps.call(h, "get_meta", {}).meta.title == "Committed before subscribing"
            end)
            test.eq(reads, 1)
        end)
        test.it("subscribes before the first board metadata read", function()
            local h = scoped.board(scoped.admin())
            local reads = 0
            steps.wait_for_meta(h.id, "a title committed during the first read", function()
                reads = reads + 1
                if reads == 1 then
                    test.eq(process.registry.lookup("work.fixture.realtime.component." .. h.id, process.registry.LOCAL), assert(process.pid()))
                    steps.call(h, "update", { title = "Committed during the first read" })
                    return false
                end
                return steps.call(h, "get_meta", {}).meta.title == "Committed during the first read"
            end)
        end)
        test.it("invalidates a READ member after an item commit without publishing a cursor", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            assert(h.call("grant", { subject_id = member.id, mask = 1 }))
            steps.wait_for_meta(h.id, "initial board metadata", function()
                return assert(member.call("get_meta", {}, h.id)).meta.status == "ready"
            end)
            local meta = assert(member.call("get_meta", {}, h.id)).meta
            test.is_nil(meta.last_event_seq)
            test.is_nil(meta.generation)
            test.is_nil(meta.item_count)
            test.is_nil(meta.category_counts)
            test.eq(meta.reindexing, "false")
            local cursor = assert(member.call("list_changes", {}, h.id)).next
            local committed = false
            steps.wait_for_meta(h.id, "cursor-free board invalidation", function(): boolean
                if not committed then
                    local response = admin.http("POST", "/" .. h.id .. "/apply",
                        { ops = { { op = "create", type = "task", values = { title = "Realtime" } } } })
                    test.eq(response.status, 200)
                    committed = true
                end
                local db = assert(sql.get("app:db"))
                local deliveries = assert(db:query("SELECT data FROM work_test_delivery WHERE user_id = $1 AND topic = $2",
                    { member.id, "component." .. h.id }))
                db:release()
                for _, row in ipairs(deliveries) do
                    local data = assert(json.decode(row.data))
                    if data.event == "work.board.invalidated" then
                        for key in pairs(data) do test.eq(key, "event") end
                        return true
                    end
                end
                return false
            end)
            local summary = assert(member.call("list", {})).boards[1]
            test.eq(summary.board_id, h.id)
            test.eq(summary.item_count, 1)
            test.eq(summary.open_count, 1)
            local feed = assert(member.call("list_changes", { cursor = cursor }, h.id))
            test.eq(#feed.items, 1)
            local result, err = member.call("set_runtime_meta", { item_count = 999 }, h.id)
            test.is_nil(result)
            test.not_nil(err)
            test.is_nil(assert(member.call("get_meta", {}, h.id)).meta.item_count)
            test.eq(assert(member.call("list", {})).boards[1].item_count, 1)
        end)
        test.it("invalidates inbound links after commit for destination-only subscribers", function()
            local admin, member = scoped.admin(), scoped.member()
            local source, destination = scoped.board(admin), scoped.board(admin)
            assert(destination.call("grant", { subject_id = member.id, mask = 1 }))
            local from, to = steps.create(source, "task"), steps.create(destination, "task")
            local request = { item = { id = to }, direction = "inward" }
            local cursor = assert(member.call("list_changes", {}, destination.id)).next
            local topic = "component." .. destination.id
            local function invalidations(): integer
                local db = assert(sql.get("app:db"))
                local deliveries = assert(db:query("SELECT data FROM work_test_delivery WHERE user_id = $1 AND topic = $2", { member.id, topic }))
                db:release()
                local found = 0
                for _, row in ipairs(deliveries) do
                    local data = assert(json.decode(row.data))
                    if data.event == "work.relations.invalidated" then
                        for key in pairs(data) do test.eq(key, "event") end
                        found = found + 1
                    end
                end
                return found
            end
            test.eq(#assert(member.call("list_links", request, destination.id)).links, 0)
            local baseline = invalidations()
            for i, op in ipairs({ "link", "unlink" }) do
                local outcome = steps.one(source, { op = op, item = from, type = "blocks", target = { board = destination.id, item = to } })
                test.eq(outcome.status, "applied")
                steps.wait_for_meta(destination.id, "destination board relation invalidation after " .. op, function(): boolean
                    return invalidations() > baseline + i - 1
                end)
                test.eq(invalidations(), baseline + i)
                local links = assert(member.call("list_links", request, destination.id)).links
                test.eq(#links, 2 - i)
                if op == "link" then
                    test.is_true(links[1].source.unavailable)
                    test.is_nil(links[1].source.board)
                    test.is_nil(links[1].source.item)
                end
                local feed = assert(member.call("list_changes", { cursor = cursor }, destination.id))
                test.eq(#feed.items, 0)
            end
        end)
        test.it("publishes pending and failed rebuilds and keeps built queries available", function()
            local admin, member = scoped.admin(), scoped.member()
            for _, kind in ipairs({ "reindex", "recompute" }) do
                local h = scoped.board(admin)
                assert(h.call("grant", { subject_id = member.id, mask = 1 }))
                steps.create(h, "task", { title = "Indexed", estimate = 5 })
                local patch
                if kind == "reindex" then
                    patch = { fields = { { code = "title", form = "text", index = "key", track = true } } }
                else
                    local task = fixture.declaration(h.prefix).item_types[3]
                    table.insert(task.fields, "child_count")
                    patch = { fields = { { code = "child_count", type = "rollup", form = "int", of = "children", fn = "count" } },
                        item_types = { task } }
                end
                reindex.hold(h.id)
                steps.call(h, "apply_schema", { declaration = patch })
                steps.wait_for_meta(h.id, "pending " .. kind, function(): boolean
                    return steps.call(h, "get_meta", {}).meta.reindexing == "true"
                end)
                reindex.refuse(h.id)
                steps.wait_for_meta(h.id, "failed " .. kind, function(): boolean
                    return assert(member.call("get_meta", {}, h.id)).meta.status == "error"
                end)
                reindex.release()
                local meta = assert(member.call("get_meta", {}, h.id)).meta
                test.eq(meta.reindexing, "false")
                test.is_true(meta.rebuild_error:find("fixture refused index backfill", 1, true) ~= nil)
                test.eq(#assert(member.call("query", {}, h.id)).items, 1)
                if kind == "reindex" then
                    local _, err = member.call("query", { where = { field = "title", op = "eq", value = "Indexed" } }, h.id)
                    test.eq(assert(err):details().code, "rebuild_failed")
                end
            end
        end)
        for _, kind in ipairs({ "reindex", "recompute" }) do
            test.it("retries " .. kind .. " after metadata publication fails", function()
                local h = scoped.board(scoped.admin())
                local member = scoped.member()
                assert(h.call("grant", { subject_id = member.id, mask = 1 }))
                local function meta(): Map
                    return assert(member.call("get_meta", {}, h.id)).meta
                end
                steps.create(h, "task", { title = "Indexed", estimate = 5 })
                reindex.hold(h.id)
                steps.call(h, "apply_schema", { declaration = rebuild_patch(h, kind) })
                local job_id = steps.board_job(h.id, reindex.job_type(kind))
                steps.wait_for_job(job_id, function() return meta().reindexing == "true" end)
                reindex.refuse_metadata(h.id)
                steps.wait_for_job(job_id, function(job)
                    local err = job.last_error :: string?
                    if job.status == "running" or (job.status == "pending" and job.scheduled_at ~= nil and err == nil) then
                        return false
                    end
                    test.is_true(err ~= nil and err:find("fixture refused rebuild metadata", 1, true) ~= nil)
                    test.eq(job.status, "pending")
                    test.not_nil(job.scheduled_at)
                    return true
                end)
                test.eq(meta().status, "reindexing")
                reindex.release()
                steps.wait_for_job(job_id, function(job)
                    return job.status == "pending" and job.scheduled_at == nil and job.last_error == nil
                end)
                test.eq(meta().status, "ready")
                test.eq(meta().reindexing, "false")
            end)
        end
    end)
end
return { run = test.run_cases(define) }
