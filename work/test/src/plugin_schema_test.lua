-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local steps = require("steps")
local provider = require("provider")
local json = require("json")
local reindex = require("reindex")

local fragment, activate, field = provider.fragment, provider.activate, provider.field
local function define()
    test.describe("plugin schema sources", function()
        test.after_each(function() reindex.release() end)
        test.it("restricts a fragment-owned sprint reference without replacing its definition", function()
            local admin, member = scoped.admin(), scoped.member()
            local h = scoped.board(admin)
            local plugin = "app:schema_provider"
            local code = "planning_sprint"
            provider.seed(h.id, {
                fields = { { code = code, type = "item", config = { item_type = "sprint" }, index = "key", track = true } },
                item_types = {
                    { id = "sprint", process = "delivery", fields = { "title" } },
                    { id = "task", fields = { code } },
                },
            })
            local activated = activate(admin, h, plugin)
            test.eq(activated.status, 200, activated.raw)
            local membership = assert(field(h, code))
            test.eq(membership.plugin, plugin)

            local restriction = { write = { { user = admin.id } } }
            local sprint = steps.create(h, "sprint", { title = "Sprint" })
            local task = steps.create(h, "task", { title = "Task", [code] = { board = h.id, item = sprint } })
            assert(h.call("grant", { subject_id = member.id, mask = 3 }))

            for _, with_id in ipairs({ false, true }) do
                local access = { write = restriction.write, read = with_id and restriction.write or nil }
                local request = { declaration = { fields = { { id = with_id and membership.id or nil, code = code, access = access } } } }
                for _, method in ipairs({ "plan_schema", "apply_schema" }) do
                    local reply = admin.http("POST", "/" .. h.id .. "/" .. method, request)
                    test.eq(reply.status, 200, reply.raw)
                end
                local compiled = assert(field(h, code))
                test.eq(compiled.id, membership.id)
                test.eq(compiled.plugin, plugin)
                test.eq(compiled.type, "item")
                test.eq(compiled.config.item_type, "sprint")
                local denied = assert(member.call("apply", { ops = { { op = "set", item = task, clear = { code } } } }, h.id))
                test.eq(denied.outcomes[1].status, "denied", json.encode(denied))
                test.eq(assert(steps.get(h, task)).item.values[code].item, sprint)

                local applied = assert(member.call("apply", {
                    ops = { { op = "set", item = task, values = { title = "Edited task" } } },
                }, h.id))
                if not with_id then
                    test.eq(applied.outcomes[1].status, "applied", json.encode(applied))
                end
            end
            local redacted = member.http("POST", "/" .. h.id .. "/get", { item = { id = task } })
            test.eq(redacted.status, 200, redacted.raw)
            test.is_nil(redacted.body.data.item.values[code])
            for _, with_id in ipairs({ false, true }) do
                local reply = admin.http("POST", "/" .. h.id .. "/apply_schema", {
                    declaration = { fields = { { id = with_id and membership.id or nil, code = code, form = "text", access = restriction } } },
                })
                test.eq(reply.status, 400, reply.raw)
                test.eq(reply.body.details.code, "plugin_schema_collision", reply.raw)
            end
            local applied = steps.one(h, { op = "set", item = task, clear = { code } })
            test.eq(applied.status, "applied", json.encode(applied))
            test.is_nil(assert(steps.get(h, task)).item.values[code])
        end)

        test.it("writes non-schema settings without resolving providers or changing the generation", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            provider.seed(h.id, fragment())
            assert(h.call("apply_schema", { declaration = { plugins = { { use = "app:schema_provider" }, { use = "app:work_plugin" } } } }))
            local before = assert(h.call("get_schema", {}))
            provider.seed(h.id, fragment(), "offline")
            local calls = provider.observe(h.id).calls
            local configured = assert(h.call("configure_plugin", { plugin = "app:work_plugin", config = { threshold = 12 } }))
            local after = assert(h.call("get_schema", {}))
            test.eq(after.generation, before.generation)
            test.eq(provider.observe(h.id).calls, calls)
            for _, plugin in ipairs(after.plugins) do
                if plugin.plugin == "app:work_plugin" then
                    test.eq(plugin.attachment_id, configured.attachment_id)
                    test.eq(plugin.config.threshold, 12)
                    return
                end
            end
            error("configured attachment missing from schema view")
        end)

        test.it("keeps plugin field ids and held values across an explicit rename", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            provider.seed(h.id, fragment("number"))
            test.eq(activate(admin, h, "app:schema_provider").status, 200)
            local id = assert(field(h, "dynamic")).id
            local item = steps.create(h, "task", { dynamic = 6 })
            provider.seed(h.id, { fields = { { id = id, code = "renamed", form = "int", index = "number" } }, item_types = { { id = "task", fields = { "renamed" } } } })
            local plan = admin.http("POST", "/" .. h.id .. "/plan_schema", { declaration = { plugins = { { use = "app:schema_provider" } } } })
            test.eq(plan.status, 200); test.eq(plan.body.data.class, "cosmetic")
            test.eq(activate(admin, h, "app:schema_provider").status, 200)
            test.eq(assert(field(h, "renamed")).id, id)
            local page = admin.http("POST", "/" .. h.id .. "/query", { where = { field = "renamed", op = "eq", value = 6 }, order = { field = "renamed" } })
            test.eq(page.status, 200); test.eq(page.body.data.items[1].id, item)
            test.eq(page.body.data.items[1].values.renamed, 6)
            test.is_nil(field(h, "dynamic"))
        end)

        test.it("refuses code id and section collisions naming both owners", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            local estimate = assert(field(h, "estimate")).id
            local cases = {
                { fields = { { code = "title", form = "text" } } },
                { fields = { { id = estimate, code = "other", form = "int" } } },
                { item_types = { { id = "task", process = "delivery", fields = {} } } },
                { processes = { { id = "delivery", states = {} } } },
                { relation_types = { { id = "blocks" } } },
            }
            for _, fragment in ipairs(cases) do
                provider.seed(h.id, fragment)
                for _, method in ipairs({ "plan_schema", "apply_schema" }) do
                    local _, err = h.call(method, { declaration = { plugins = { { use = "app:schema_provider" } } } })
                    test.not_nil(err); test.not_nil(err:details(), steps.detail(err) .. json.encode(fragment)); test.eq(err:details().code, "plugin_schema_collision")
                    test.eq(err:details().first, "board"); test.eq(err:details().second, "app:schema_provider")
                    local response = admin.http("POST", "/" .. h.id .. "/" .. method, { declaration = { plugins = { { use = "app:schema_provider" } } } })
                    test.eq(response.status, 400); test.eq(response.body.details.code, "plugin_schema_collision")
                end
            end
            provider.seed(h.id, { fields = { { code = "plugin_score", form = "int" } } })
            local _, err = h.call("plan_schema", { declaration = { plugins = { { use = "app:schema_template" }, { use = "app:schema_provider" } } } })
            test.eq(err:details().code, "plugin_schema_collision")
            test.eq(err:details().first, "app:schema_template"); test.eq(err:details().second, "app:schema_provider")
            test.eq(assert(h.call("get_schema", {})).generation, 1)
            test.eq(activate(admin, h, "app:schema_template").status, 200)
            local score_id = assert(field(h, "plugin_score")).id
            provider.seed(h.id, { fields = { { id = score_id, code = "stolen", form = "int" } } })
            local _, stolen = h.call("plan_schema", { declaration = { plugins = { { use = "app:schema_template" }, { use = "app:schema_provider" } } } })
            test.eq(stolen:details().code, "plugin_schema_collision")
            test.eq(stolen:details().first, "app:schema_template"); test.eq(stolen:details().second, "app:schema_provider")
            for _, method in ipairs({ "plan_schema", "apply_schema" }) do
                local claim = admin.http("POST", "/" .. h.id .. "/" .. method, { declaration = { fields = { { id = score_id, code = "board_claim", form = "int" } } } })
                test.eq(claim.status, 400)
                test.eq(claim.body.details.code, "plugin_schema_collision")
                test.eq(claim.body.details.first, "app:schema_template"); test.eq(claim.body.details.second, "board")
            end
        end)

        test.it("validates fragment shape vocabulary size and full new types", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            for _, bad in ipairs({ { key_prefix = "BAD" }, { plugins = {} }, { fields = { { code = "bad", mystery = true } } },
                { item_types = { { id = "new_type", fields = {} } } }, { fields = { { code = "big", form = "text", config = { huge = string.rep("x", 262145) } } } } }) do
                provider.seed(h.id, bad)
                local _, err = h.call("plan_schema", { declaration = { plugins = { { use = "app:schema_provider" } } } })
                test.not_nil(err)
                test.eq(err:kind(), errors.INVALID)
                if bad.fields and bad.fields[1].code == "big" then test.eq(err:details().code, "plugin_fragment_too_large") end
                local response = activate(admin, h, "app:schema_provider")
                test.eq(response.status, 400)
                test.eq(assert(h.call("get_schema", {})).generation, 1)
            end
            provider.seed(h.id, { fields = { { code = "plugin_value", form = "int" } },
                processes = { { id = "plugin_flow", states = { { id = "open", category = "started" } }, initial = "open" } },
                item_types = { { id = "plugin_type", process = "plugin_flow", fields = { "plugin_value" } } }, relation_types = { { id = "plugin_link" } } })
            test.eq(activate(admin, h, "app:schema_provider").status, 200)
            local view = assert(h.call("get_schema", {}))
            for _, section in ipairs({ "item_types", "processes", "relation_types" }) do
                local found = false
                for _, entry in ipairs(view.compiled[section]) do if entry.plugin == "app:schema_provider" then found = true end end
                test.is_true(found, section)
            end
        end)

        test.it("refuses deactivation while own declarations or another plugin reference contributions", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            provider.seed(h.id, { fields = { { code = "shared", form = "int" } },
                processes = { { id = "plugin_flow", states = { { id = "open", category = "started" } }, initial = "open" } },
                item_types = { { id = "plugin_type", process = "plugin_flow", fields = { "shared" } } }, relation_types = { { id = "plugin_link" } } })
            test.eq(activate(admin, h, "app:schema_provider").status, 200)
            local refs = {
                { item_types = { { id = "own", process = "delivery", fields = { "shared" } } } },
                { item_types = { { id = "own", process = "plugin_flow", fields = {} } } },
                { item_types = { { id = "own", process = "delivery", fields = {}, parent_types = { "plugin_type" } } } },
                { processes = { { id = "own_flow", initial = "open", states = { { id = "open", category = "started" } },
                    transitions = { { id = "check", from = { "open" }, to = "open", when = { rel = "plugin_link", q = "some", where = { field = "state", op = "eq", value = "open" } } } } } } },
            }
            for _, ref in ipairs(refs) do
                ref.plugins = {}
                local _, err = h.call("plan_schema", { declaration = ref })
                test.not_nil(err); test.eq(err:details().code, "plugin_seam_in_use"); test.not_nil(err:details().reference)
                test.eq(err:details().plugin, "app:schema_provider")
                local response = admin.http("POST", "/" .. h.id .. "/apply_schema", { declaration = ref })
                test.eq(response.status, 400); test.eq(response.body.details.code, "plugin_seam_in_use")
            end
            -- The provider keeps a reference to the template's field.
            local other = scoped.board(admin)
            provider.seed(other.id, { item_types = { { id = "dependent", process = "delivery", fields = { "plugin_score" } } } })
            assert(other.call("apply_schema", { declaration = { plugins = { { use = "app:schema_template" }, { use = "app:schema_provider" } } } }))
            local _, err = other.call("apply_schema", { declaration = { plugins = { { use = "app:schema_provider" } } } })
            test.eq(err:details().code, "plugin_seam_in_use"); test.eq(err:details().owner, "app:schema_provider")
        end)

        test.it("refuses source failures without changing the generation and tolerates offline checks", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            for _, id in ipairs({ "app:schema_ungranted", "app:schema_unresolvable", "app:schema_provider" }) do
                for _, method in ipairs({ "plan_schema", "apply_schema" }) do
                    local before = assert(h.call("get_schema", {})).generation
                    local response = admin.http("POST", "/" .. h.id .. "/" .. method, { declaration = { plugins = { { use = id } } } })
                    test.is_true(response.status >= 400)
                    test.eq(assert(h.call("get_schema", {})).generation, before)
                end
            end
            for _, mode in ipairs({ "offline", "malformed" }) do
                provider.seed(h.id, fragment(), mode)
                for _, method in ipairs({ "plan_schema", "apply_schema" }) do
                    local _, err = h.call(method, { declaration = { plugins = { { use = "app:schema_provider" } } } })
                    test.not_nil(err); test.eq(err:kind(), mode == "offline" and errors.UNAVAILABLE or errors.INTERNAL)
                    test.eq(assert(h.call("get_schema", {})).generation, 1)
                end
            end
            provider.seed(h.id, fragment())
            test.eq(activate(admin, h, "app:schema_provider").status, 200)
            provider.seed(h.id, fragment(), "offline")
            local view = admin.http("POST", "/" .. h.id .. "/get_schema", { check_plugins = true })
            test.eq(view.status, 200); test.eq(view.body.data.plugins[1].lifecycle.state, "failed")
            local calls = provider.observe(h.id).calls
            test.eq(admin.http("POST", "/" .. h.id .. "/apply_schema", { declaration = { plugins = {} } }).status, 200)
            test.eq(provider.observe(h.id).calls, calls)
            test.is_nil(field(h, "dynamic"))
        end)
    end)
end
return { run = test.run_cases(define) }
