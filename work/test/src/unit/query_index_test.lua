-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local scoped = require("scoped")
local sql = require("sql")
local tables = require("tables")
local board_repo = require("board_repo")
local board_fold = require("board_fold")
local lifecycle = require("lifecycle")

local function define()
    test.describe("query indexes", function()
        test.it("prefixes every generated board table and index", function()
            local h = fixture.board()
            steps.create(h, "task", { title = "Searchable text", estimate = 7 })
            local names = tables.names(h.id)
            local db = assert(sql.get("app:db"))
            local pg = db:type() == "postgres"
            local objects = assert(db:query(pg and [[
                SELECT tablename AS name FROM pg_tables WHERE schemaname = current_schema() AND tablename IN ($1, $2)
                UNION ALL SELECT indexname AS name FROM pg_indexes WHERE schemaname = current_schema() AND tablename IN ($1, $2)
            ]] or [[
                SELECT name FROM sqlite_master WHERE tbl_name IN ($1, $2) AND type IN ('table', 'index')
                    AND name NOT GLOB 'sqlite_autoindex_*'
            ]], { names.item, names.set }))
            db:release()
            local found: { [string]: boolean } = {}
            for _, object in ipairs(objects) do
                local name = tostring(object.name)
                test.eq(name:sub(1, 14), "kickside_work_", name)
                test.is_true(#name <= 63, name)
                found[name] = true
            end
            test.is_true(found[names.item])
            test.is_true(found[names.set])
            test.is_true(found[names.set .. "_lookup"])
            if pg then
                test.is_true(found[names.item .. "_pkey"])
                test.is_true(found[names.set .. "_pkey"])
            end
        end)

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

            local db = assert(sql.get("app:db"))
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
            local db = assert(sql.get("app:db"))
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
            db = assert(sql.get("app:db"))
            local row = assert(db:query("SELECT * FROM " .. names.item .. " LIMIT 1", {}))[1]
            test.is_nil(row["f" .. field .. "_key"])
            db:release()
        end)
        test.it("drops generated tables on board deletion", function()
            local h = fixture.board()
            steps.create(h, "task", { estimate = 2 })
            local names = tables.names(h.id)
            local deletion = steps.call(h, "delete", {})
            steps.deleted(h.id, nil, deletion.job_id :: string)
            local db = assert(sql.get("app:db"))
            local _, err = db:query("SELECT * FROM " .. names.item, {})
            test.not_nil(err)
            db:release()
        end)
        test.it("restores every generated index row by replaying the board's facts", function()
            local h = fixture.board()
            local first = steps.create(h, "task", { estimate = 3 })
            local second = steps.create(h, "task", { estimate = 7 })
            local third = steps.create(h, "task", { estimate = 9 })
            steps.one(h, { op = "set", item = first, values = { estimate = 11 } })
            local events = steps.events(h)
            local db = assert(sql.get("app:db"))
            local board = assert(board_repo.get(db, h.id))
            local names = tables.names(h.id)
            local column = "f" .. board.model.fields.estimate.id .. "_number"
            local tx = assert(db:begin())
            local removed = assert(lifecycle.delete_board(tx, db:type(), h.id, 100))
            test.is_true(removed.success)
            for _, event in ipairs(events) do
                assert(board_fold.fold(tx, db:type(), 100, h.id, { event }, event.seq, 5000))
            end
            local rows = assert(tx:query("SELECT item_id, " .. column .. " AS estimate FROM " .. names.item, {}))
            assert(tx:rollback())
            db:release()
            test.eq(#rows, 3)
            local expected = { [first] = 11, [second] = 7, [third] = 9 }
            for _, row in ipairs(rows) do
                test.eq(tonumber(row.estimate), expected[row.item_id])
                expected[row.item_id] = nil
            end
            test.is_true(next(expected) == nil)
        end)
    end)
end
return { run = test.run_cases(define) }
