-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_repo = require("board_repo")
-- Layout changes, backfill ranges and lifecycle cascades keep queries explicit.
local scoped = require("scoped")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local tables = require("tables")
local board_fold = require("board_fold")
local rollup_fixture = require("rollup_fixture")
local lifecycle = require("lifecycle")
local reindex = require("reindex")

local function define()
    test.describe("query indexes", function()
        test.it("preserves repeated list members while writing one membership key", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            for _, field in ipairs(declaration.fields) do
                if field.code == "labels" then
                    field.cardinality = "list"
                    field.index = "key"
                    field.config = { case = "insensitive" }
                end
            end
            local h = fixture.board({ declaration = declaration })
            local item = steps.create(h, "task", { labels = { "alpha", "beta", "alpha", "Alpha" } })
            local stored = assert(steps.get(h, item)).item.values.labels
            test.eq(table.concat(stored, ","), "alpha,beta,alpha,Alpha")
            local matched = assert(h.call("query", { where = { field = "labels", op = "has", value = "alpha" } }))
            test.eq(#matched.items, 1)
            test.eq(matched.items[1].id, item)

            local db = assert(database.open())
            local names = tables.names(h.id)
            local members = assert(db:query("SELECT value_key FROM " .. names.set .. " WHERE item_id = $1 ORDER BY value_key", { item }))
            db:release()
            test.eq(#members, 2)
            test.eq(members[1].value_key, "alpha")
            test.eq(members[2].value_key, "beta")
        end)

        test.it("fills new columns in bounded slot batches and refuses retired fields", function()
            local h = scoped.board(scoped.admin())
            for _ = 1, 3 do steps.create(h, "task", { title = "indexed later" }) end
            assert(h.call("apply_schema", { declaration = { fields = { { code = "title", form = "text", index = "key", track = true } } } }))
            steps.wait_for("index backfill", function(): boolean
                local page = assert(h.call("query", { where = { field = "title", op = "eq", value = "indexed later" } }))
                if page.reindexing then test.eq(#page.items, 0); return false end
                test.eq(#page.items, 3)
                return true
            end)
            local db = assert(database.open())
            local board = assert(board_repo.get(db, h.id))
            local field = board.model.fields.title.id
            local names = tables.names(h.id)
            test.eq(assert(fixture.count(db, "SELECT COUNT(*) AS n FROM " .. names.item, {})), 3)
            db:release()
            local retired = fixture.declaration(h.prefix)
            for _, item_type in ipairs(retired.item_types) do
                local kept = {}
                for _, code in ipairs(item_type.fields) do if code ~= "title" then kept[#kept + 1] = code end end
                item_type.fields = kept
            end
            steps.archive_fields(h, { remove = { fields = { "title" } }, item_types = retired.item_types })
            local _, err = h.call("query", { where = { field = "title", op = "eq", value = "indexed later" } })
            test.eq(err:kind(), errors.INVALID); test.eq(err:details().field, "title"); test.eq(err:details().code, "unknown_field")
            db = assert(database.open())
            local row = assert(db:query("SELECT * FROM " .. names.item .. " LIMIT 1", {}))[1]
            test.is_nil(row["f" .. field .. "_key"])
            db:release()
        end)

        test.after_each(function() reindex.release() end)

        test.it("backfills current item values after concurrent edits", function()
            local h = scoped.board(scoped.admin())
            local a = steps.create(h, "task", { title = "old" })
            local b = steps.create(h, "task", { title = "old" })
            reindex.hold(h.id)
            local schema = steps.call(h, "apply_schema", {
                declaration = { fields = { { code = "title", form = "text", index = "key", track = true } } },
            })
            local old = { where = { field = "title", op = "eq", value = "old" } }
            local count = steps.call(h, "count", old)
            test.is_true(count.reindexing)
            test.is_nil(count.total)
            local edit = steps.one(h, { op = "set", item = a, values = { title = "updated" } })
            test.eq(edit.status, "applied")
            reindex.release()
            steps.wait_for_meta(h.id, "index backfill", function(): boolean
                return not steps.call(h, "query", old).reindexing
            end)
            local previous = steps.call(h, "query", old)
            test.eq(#previous.items, 1)
            test.eq(previous.items[1].id, b)
            local updated = steps.call(h, "query", { where = { field = "title", op = "eq", value = "updated" } })
            test.eq(#updated.items, 1)
            test.eq(updated.items[1].id, a)
            test.is_true(updated.as_of > schema.seq)
        end)

        test.it("answers built fields while another field awaits indexing", function()
            local h = scoped.board(scoped.admin())
            local item = steps.create(h, "task", { title = "later" })
            reindex.hold(h.id)
            steps.call(h, "apply_schema", {
                declaration = { fields = { { code = "title", form = "text", index = "key", track = true } } },
            })
            local page = steps.call(h, "query", { where = { field = "state", op = "eq", value = "open" } })
            test.is_false(page.reindexing)
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, item)
            test.eq(steps.call(h, "count", {}).total, 1)
            local where = { field = "title", op = "eq", value = "later" }
            test.is_true(steps.call(h, "query", { where = where }).reindexing)
            test.is_true(steps.call(h, "query", { order = { field = "title" } }).reindexing)
            local grouped = steps.call(h, "query", { group_by = "title" })
            test.is_true(grouped.reindexing)
            test.is_nil(grouped.groups)
            test.is_nil(grouped.group_after)
            reindex.release()
            steps.wait_for_meta(h.id, "title index", function(): boolean
                return not steps.call(h, "query", { where = where }).reindexing
            end)
            test.eq(steps.call(h, "count", { where = where }).total, 1)
        end)

        test.it("keeps rank, parent, descendants, trash and restore consistent", function()
            local h = fixture.board()
            local a, b = steps.create(h, "task"), steps.create(h, "task")
            local child = steps.create(h, "task", {}, a)
            local grandchild = steps.create(h, "task", {}, child)
            test.eq(#assert(h.call("query", { where = { field = "path_under", op = "has", value = a } })).items, 2)
            steps.one(h, { op = "parent", item = child, parent = b })
            test.eq(#assert(h.call("query", { where = { field = "path_under", op = "has", value = a } })).items, 0)
            test.eq(#assert(h.call("query", { where = { field = "path_under", op = "has", value = b } })).items, 2)
            local page = assert(h.call("query", { where = { field = "parent", op = "eq", value = b } }))
            test.eq(page.items[1].id, child)
            test.eq(#assert(h.call("query", { where = { field = "parent", op = "is_null", value = true } })).items, 2)
            steps.one(h, { op = "rank", item = b, before = a })
            test.eq(assert(h.call("query", {})).items[1].id, b)
            steps.one(h, { op = "delete", item = b })
            test.eq(assert(h.call("count", {})).total, 1)
            test.eq(#assert(h.call("query", { include_trashed = true })).items, 4)
            steps.one(h, { op = "restore", item = b })
            test.eq(assert(h.call("count", {})).total, 4)
            test.eq(assert(h.call("get", { item = { id = grandchild } })).item.life, "live")
        end)

        test.it("indexes rollups after finish recomputes them", function()
            local d = rollup_fixture.declaration()
            d.fields[7].index = "number"
            local h = fixture.board({ declaration = d })
            local parent = steps.create(h, "parent")
            local child = steps.create(h, "child", { points = 3 }, parent)
            local page = assert(h.call("query", { where = { field = "total", op = "eq", value = 3 } }))
            test.eq(#page.items, 1); test.eq(page.items[1].id, parent)
            steps.one(h, { op = "set", item = child, values = { points = 9 } })
            test.eq(#assert(h.call("query", { where = { field = "total", op = "eq", value = 3 } })).items, 0)
            test.eq(assert(h.call("query", { where = { field = "total", op = "eq", value = 9 } })).items[1].id, parent)
        end)

        test.it("drops generated tables on board deletion", function()
            local h = fixture.board()
            steps.create(h, "task", { estimate = 2 })
            local names = tables.names(h.id)
            local deletion = steps.call(h, "delete", {})
            steps.deleted(h.id, nil, deletion.job_id :: string)
            local db = assert(database.open())
            local _, err = db:query("SELECT * FROM " .. names.item, {})
            test.not_nil(err)
            db:release()
        end)

        test.it("keeps a live board's generated rows across a retention sweep", function()
            local h = fixture.board()
            local item = steps.create(h, "task", { estimate = 7 })
            steps.retention_sweep()
            local page = steps.call(h, "query", { where = { field = "estimate", op = "eq", value = 7 } })
            test.eq(#page.items, 1)
            test.eq(page.items[1].id, item)
        end)

        test.it("backfills more than 500 rows under the stored board identity", function()
            local admin = scoped.admin()
            local d = fixture.declaration(fixture.fresh_prefix())
            local h = scoped.board(admin, d)
            for batch = 1, 3 do
                local ops = {}
                for _ = 1, (batch == 3 and 151 or 200) do ops[#ops + 1] = { op = "create", type = "task", values = { title = "backfill" } } end
                assert(steps.apply(h, ops))
            end
            local schema = steps.call(h, "apply_schema", { declaration = { fields = { { code = "title", form = "text", index = "key", track = true } } } })
            steps.wait_for("all index batches", function(): boolean
                return not assert(h.call("count", { where = { field = "title", op = "eq", value = "backfill" } })).reindexing
            end)
            test.eq(assert(h.call("count", { where = { field = "title", op = "eq", value = "backfill" } })).total, 551)
            local events = steps.events(h)
            test.eq(events[#events].seq, schema.seq, "backfill leaves the board head unchanged")
            test.eq(steps.call(h, "get_schema", {}).as_of, schema.seq, "backfill leaves as_of unchanged")
        end)

        test.it("restores every generated index row by replaying the board's facts", function()
            local h = fixture.board()
            local first = steps.create(h, "task", { estimate = 3 })
            local second = steps.create(h, "task", { estimate = 7 })
            local third = steps.create(h, "task", { estimate = 9 })
            steps.one(h, { op = "set", item = first, values = { estimate = 11 } })
            local events = steps.events(h)
            local removed = assert(database.with_tx(function(tx, dialect)
                return lifecycle.delete_board(tx, dialect, h.id, 100)
            end))
            test.is_true(removed.success)

            local db = assert(database.open())
            local names = tables.names(h.id)
            local _, missing = db:query("SELECT * FROM " .. names.item, {})
            test.not_nil(missing)
            for _, event in ipairs(events) do
                local tx = assert(db:begin())
                assert(board_fold.fold(tx, db:type(), 100, h.id, { event }, event.seq, 5000))
                assert(tx:commit())
            end
            test.eq(assert(fixture.count(db, "SELECT COUNT(*) AS n FROM " .. names.item, {})), 3)
            db:release()
            for _, expected in ipairs({ { first, 11 }, { second, 7 }, { third, 9 } }) do
                local page = steps.call(h, "query", { where = { field = "estimate", op = "eq", value = expected[2] } })
                test.eq(#page.items, 1)
                test.eq(page.items[1].id, expected[1])
            end
        end)

        test.it("refuses schemas beyond index capabilities and limits", function()
            local h = fixture.board({ bare = true })
            local d = fixture.declaration(h.prefix)
            d.fields = {}
            local codes = {}
            for i = 1, 61 do
                local code = "indexed_" .. i
                d.fields[i] = { code = code, form = "int", index = "number" }
                codes[i] = code
            end
            d.item_types = { { id = "task", process = "delivery", fields = codes } }
            local _, err = h.call("apply_schema", { declaration = d })
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "index_limit"); test.eq(err:details().limit, 60)
            d.fields = { { code = "structured", form = "record", index = "key" } }
            d.item_types = { { id = "task", process = "delivery", fields = { "structured" } } }
            _, err = h.call("apply_schema", { declaration = d })
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "invalid_schema"); test.eq(err:details().field, "structured")
        end)
    end)
end
return { run = test.run_cases(define) }
