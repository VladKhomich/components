-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local fixture = require("fixture")
local steps = require("steps")
local provider = require("provider")
local sql = require("sql")
local tables = require("tables")
local board_repo = require("board_repo")
local schema_repo = require("schema_repo")
local board_fold = require("board_fold")
local values = require("values")
local uuid = require("uuid")
local json = require("json")
local domain = require("domain")
local reindex = require("reindex")

local fragment, activate, field = provider.fragment, provider.activate, provider.field

local function define()
    test.describe("plugin schema sources", function()
        test.after_each(function() reindex.release() end)

        test.it("composes template fields into board types with indexes and enforces access", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            test.eq(activate(admin, h, "app:schema_template").status, 200)
            local view = assert(h.call("get_schema", {}))
            test.eq(view.plugins[1].plugin, "app:schema_template")
            test.not_nil(view.plugins[1].digest)
            for _, own in ipairs(view.declaration.fields) do test.is_true(own.code ~= "plugin_score") end
            test.eq(assert(field(h, "plugin_score")).plugin, "app:schema_template")
            local a = steps.create(h, "task", { plugin_score = 7, plugin_secret = 9 })
            steps.create(h, "task", { plugin_score = 2 })
            local page = admin.http("POST", "/" .. h.id .. "/query", { where = { field = "plugin_score", op = "gte", value = 2 }, order = { field = "plugin_score", dir = "desc" } })
            test.eq(page.status, 200); test.eq(page.body.data.items[1].id, a); test.eq(#page.body.data.items, 2)
            local db = assert(sql.get("app:db"))
            local names = tables.names(h.id)
            local id = assert(field(h, "plugin_score")).id
            local rows = assert(db:query("SELECT f" .. id .. "_number AS score FROM " .. names.item .. " ORDER BY f" .. id .. "_number DESC", {}))
            test.eq(tonumber(rows[1].score), 7)
            local indexes
            if db:type() == "postgres" then indexes = assert(db:query("SELECT indexdef AS definition FROM pg_indexes WHERE tablename = $1", { names.item }))
            else indexes = assert(db:query("SELECT sql AS definition FROM sqlite_master WHERE type = 'index' AND tbl_name = $1", { names.item })) end
            local found = false
            for _, row in ipairs(indexes) do if tostring(row.definition):find("f" .. id .. "_number", 1, true) then found = true end end
            test.is_true(found)
            db:release()
            assert(h.call("grant", { subject_id = member.id, mask = 3 }))
            local read = member.http("POST", "/" .. h.id .. "/get", { item = { id = a } })
            test.eq(read.status, 200); test.is_nil(read.body.data.item.values.plugin_secret)
            local denied = member.http("POST", "/" .. h.id .. "/query", { order = { field = "plugin_secret" } })
            test.eq(denied.status, 403); test.eq(denied.body.details.code, "field_denied")
            local write = assert(member.call("apply", { ops = { { op = "set", item = a, values = { plugin_secret = 3 } } } }, h.id))
            test.eq(write.outcomes[1].status, "denied")
            local expanded = admin.http("POST", "/" .. h.id .. "/apply_schema", {
                declaration = { fields = { { code = "plugin_secret", access = { read = { { user = member.id } } } } } },
            })
            test.eq(expanded.status, 400, expanded.raw)
            test.eq(expanded.body.details.code, "invalid_access")
        end)

        test.it("pins provider answers refreshes named plugins and backfills new indexes", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            local function expect_ok(reply: scoped.Reply, action: string)
                test.eq(reply.status, 200, action .. ": " .. reply.raw)
            end
            provider.seed(h.id, fragment())
            expect_ok(activate(admin, h, "app:schema_provider", "activate"), "activate provider")
            test.eq(provider.observe(h.id).actor, admin.id)
            local f = assert(field(h, "dynamic"))
            local item = steps.create(h, "task", { dynamic = 4 })
            local changed = fragment()
            changed.fields[#changed.fields + 1] = { code = "added", form = "text", index = "key" }
            changed.item_types[1].fields[#changed.item_types[1].fields + 1] = "added"
            provider.seed(h.id, changed)
            local calls_before_read = provider.observe(h.id).calls
            assert(h.call("get_schema", {}))
            test.eq(provider.observe(h.id).calls, calls_before_read)
            local view = admin.http("POST", "/" .. h.id .. "/get_schema", { check_plugins = true })
            expect_ok(view, "check plugins")
            test.is_true(view.body.data.plugins[1].outdated)
            test.eq(assert(field(h, "dynamic")).index, "none")
            local calls = provider.observe(h.id).calls
            local note = { declaration = { fields = { { code = "note", form = "text" } } } }
            expect_ok(admin.http("POST", "/" .. h.id .. "/plan_schema", note), "plan a board field")
            test.eq(provider.observe(h.id).calls, calls)
            expect_ok(admin.http("POST", "/" .. h.id .. "/apply_schema", note), "apply a board field")
            test.eq(provider.observe(h.id).calls, calls)
            expect_ok(activate(admin, h, "app:schema_provider", "activate"), "replay activation")
            test.eq(provider.observe(h.id).calls, calls)
            local plan = admin.http("POST", "/" .. h.id .. "/plan_schema", { declaration = { plugins = { { use = "app:schema_provider" } } } })
            expect_ok(plan, "plan the provider refresh")
            test.eq(plan.body.data.class, "additive")
            expect_ok(activate(admin, h, "app:schema_provider", "refresh"), "refresh provider")
            test.eq(assert(field(h, "dynamic")).id, f.id)
            local previous = json.decode(provider.observe(h.id).previous :: string)
            test.eq(previous.digest, view.body.data.plugins[1].digest)
            changed.fields[1].index = "number"
            provider.seed(h.id, changed)
            plan = admin.http("POST", "/" .. h.id .. "/plan_schema", { declaration = { plugins = { { use = "app:schema_provider" } } } })
            expect_ok(plan, "plan the index change")
            test.eq(plan.body.data.class, "semantic")
            reindex.hold(h.id)
            expect_ok(activate(admin, h, "app:schema_provider", "index"), "publish the index change")
            local rebuilding = admin.http("POST", "/" .. h.id .. "/query", { order = { field = "dynamic" } })
            expect_ok(rebuilding, "query during the held rebuild")
            test.is_true(rebuilding.body.data.reindexing)
            test.eq(#rebuilding.body.data.items, 0)
            test.eq(steps.one(h, { op = "set", item = item, values = { dynamic = 8 } }).status, "applied")
            local edit_as_of = steps.call(h, "get_schema", {}).as_of
            reindex.release()
            steps.wait_for_meta(h.id, "plugin index backfill", function(): boolean
                local page = admin.http("POST", "/" .. h.id .. "/query", { where = { field = "dynamic", op = "eq", value = 8 } })
                expect_ok(page, "query the rebuilt index")
                if page.body.data.reindexing then test.eq(#page.body.data.items, 0); return false end
                test.eq(page.body.data.items[1].id, item)
                return true
            end)
            test.eq(#steps.call(h, "query", { where = { field = "dynamic", op = "eq", value = 4 } }).items, 0)
            test.eq(steps.call(h, "get_schema", {}).as_of, edit_as_of)
            local db = assert(sql.get("app:db"))
            local board = assert(board_repo.get(db, h.id))
            test.not_nil(board.model.fields.added)
            test.eq(tonumber(assert(db:query("SELECT f" .. f.id .. "_number AS v FROM " .. tables.names(h.id).item, {}))[1].v), 8)
            db:release()
            local calls_before_config = provider.observe(h.id).calls
            local configured = admin.http("POST", "/" .. h.id .. "/configure_plugin", { plugin = "app:schema_provider", config = { extra = true } })
            expect_ok(configured, "configure provider")
            test.eq(configured.body.data.attachment_id, view.body.data.plugins[1].attachment_id)
            test.is_true(provider.observe(h.id).calls > calls_before_config)
            test.not_nil(field(h, "configured"))
            local current = assert(h.call("get_schema", {}))
            test.is_true(current.plugins[1].config.extra)
            test.is_true(current.as_of >= configured.body.data.as_of)
            test.is_true(not admin.http("POST", "/" .. h.id .. "/get_schema", { check_plugins = true }).body.data.plugins[1].outdated)

            local populated = steps.create(h, "task", { configured = 9 })
            local refused = admin.http("POST", "/" .. h.id .. "/configure_plugin", { plugin = "app:schema_provider", config = { extra = false } })
            test.eq(refused.status, 400, refused.raw)
            test.eq(refused.body.details.code, "migration_required")
            test.eq(refused.body.details.changes[1].what, "field.remove")
            test.is_true(assert(h.call("get_schema", {})).plugins[1].config.extra)
            test.eq(assert(steps.get(h, populated)).item.values.configured, 9)
        end)

        test.it("activates template contributions at create and removes their columns with the plugin", function()
            local admin = scoped.admin()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.plugins = { { use = "app:schema_template" } }
            local response = admin.http("POST", "", { idempotency_key = uuid.v4(), declaration = d })
            test.eq(response.status, 200)
            local id = response.body.data.board_id
            local view = assert(admin.call("get_schema", {}, id))
            local score
            for _, f in ipairs(view.compiled.fields) do if f.code == "plugin_score" then score = f.id end end
            test.not_nil(score)
            local removed = admin.http("POST", "/" .. id .. "/apply_schema", { declaration = { plugins = {} } })
            test.eq(removed.status, 200)
            view = assert(admin.call("get_schema", {}, id))
            for _, plugin in ipairs(view.plugins) do test.eq(plugin.active, false) end
            for _, f in ipairs(view.compiled.fields) do test.is_true(f.code ~= "plugin_score") end
            local db = assert(sql.get("app:db"))
            local columns
            if db:type() == "postgres" then
                columns = assert(db:query("SELECT column_name AS name FROM information_schema.columns WHERE table_name = $1", { tables.names(id).item }))
            else columns = assert(db:query("PRAGMA table_info(" .. tables.names(id).item .. ")", {})) end
            for _, column in ipairs(columns) do test.is_true(column.name ~= "f" .. score .. "_number") end
            db:release()
        end)

        test.it("rebuilds from events while the provider is offline and replays unchanged receipts", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            provider.seed(h.id, fragment())
            test.eq(activate(admin, h, "app:schema_provider", "first").status, 200)
            test.eq(activate(admin, h, "app:schema_provider", "same").status, 200)
            local before = assert(h.call("get_schema", {}))
            provider.seed(h.id, fragment(), "offline")
            local calls = provider.observe(h.id).calls
            local retry = activate(admin, h, "app:schema_provider", "same")
            test.eq(retry.status, 200); test.is_true(retry.body.data.replayed)
            test.eq(provider.observe(h.id).calls, calls)
            local conflict = admin.http("POST", "/" .. h.id .. "/apply_schema", { declaration = { plugins = { { use = "app:schema_provider" } } }, key = "same", source = "different" })
            test.eq(conflict.status, 409)
            local events = steps.events(h) :: { domain.RawEvent }
            local db = assert(sql.get("app:db"))
            local tx = assert(db:begin())
            local rebuilt = uuid.v4()
            local _, err = board_fold.fold(tx, db:type(), 100, rebuilt, events, events[#events].seq :: integer, 5000)
            test.is_nil(err, steps.detail(err))
            local board = assert(board_repo.get(tx, rebuilt))
            test.eq(values.canonical(board.compiled), values.canonical(before.compiled))
            local generation = assert(schema_repo.generation(tx, rebuilt, board.generation))
            test.eq(values.canonical(generation.declaration), values.canonical(before.declaration))
            assert(tx:rollback()); db:release()
            test.eq(provider.observe(h.id).calls, calls)
        end)
    end)
end
return { run = test.run_cases(define) }
