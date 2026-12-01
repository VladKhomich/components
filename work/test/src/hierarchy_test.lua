-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Subtree validation and set-based descendant path rewrites.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local rows = require("rows")

type Map = { [string]: unknown }

local function define()
    test.describe("descendant lifecycle acceptance", function()
        test.it("accepts one fenced lifecycle change across many descendant subjects", function()
            local h = fixture.board()
            local root = steps.create(h, "task")
            local ops = {}
            for _ = 1, 30 do ops[#ops + 1] = { op = "create", type = "task", parent = root } end
            local children = assert(steps.apply(h, ops)).outcomes
            test.eq(steps.one(h, { op = "delete", item = root }).status, "applied")
            for _, child in ipairs(children) do
                local item = assert(steps.get(h, child.item)).item
                test.eq(item.life, "trashed")
                test.eq(item.version, 2)
            end
        end)
        test.it("deletes and restores overlapping subtrees in one atomic command", function()
            local h = fixture.board()
            local parent = steps.create(h, "task")
            local child = steps.create(h, "task", nil, parent)
            local out = assert(steps.apply(h, {
                { op = "delete", item = parent },
                { op = "restore", item = child },
            }))
            test.is_false(out.applied)
            test.eq(out.outcomes[2].findings[1].code, "parent_trashed")
            local restored = assert(steps.apply(h, {
                { op = "delete", item = parent },
                { op = "restore", item = parent },
                { op = "set", item = child, values = { title = "restored" } },
            }))
            test.is_true(restored.applied)
            test.eq(steps.version(h, parent), 3)
            test.eq(steps.version(h, child), 4)
            test.eq(assert(steps.get(h, child)).item.values.title, "restored")
            test.eq(assert(steps.get(h, child)).item.life, "live")
        end)
        test.it("versions descendants and prepares later edits against their trashed state", function()
            local h = fixture.board()
            local parent = steps.create(h, "task")
            local child = steps.create(h, "task", { title = "child" }, parent)
            local out = assert(steps.apply(h, { { op = "delete", item = parent }, { op = "set", item = child, values = { title = "edit" } } }))
            test.is_false(out.applied)
            test.eq(out.outcomes[2].findings[1].code, "item_trashed")
            test.eq(steps.one(h, { op = "delete", item = parent }).status, "applied")
            test.eq(steps.version(h, child), 2)
            test.eq(steps.one(h, { op = "restore", item = parent }).status, "applied")
            test.eq(steps.version(h, child), 3)
        end)
    end)

    test.describe("hierarchy bounds", function()
        test.it("requires a declared parent when creating an item", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.item_types[#d.item_types + 1] = { id = "sub_task", process = "delivery", parent_types = { "epic" } }
            local h = fixture.board({ declaration = d })
            local parent = steps.create(h, "epic")
            local refused = steps.one(h, { op = "create", type = "sub_task" })
            test.eq(refused.status, "invalid")
            test.eq(refused.findings[1].code, "parent_required")
            test.eq(refused.findings[1].field, "parent")
            local child = steps.create(h, "sub_task", nil, parent)
            test.eq(assert(steps.get(h, child)).item.parent, parent)
        end)

        test.it("rejects moving an item that requires a parent to the root", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.item_types[#d.item_types + 1] = { id = "sub_task", process = "delivery", parent_types = { "epic" } }
            local h = fixture.board({ declaration = d })
            local parent = steps.create(h, "epic")
            local child = steps.create(h, "sub_task", nil, parent)
            local refused = steps.one(h, { op = "parent", item = child, parent = false })
            test.eq(refused.status, "invalid")
            test.eq(refused.findings[1].code, "parent_required")
            test.eq(refused.findings[1].field, "parent")
            test.eq(assert(steps.get(h, child)).item.parent, parent)
            local other = steps.create(h, "epic")
            test.eq(steps.one(h, { op = "parent", item = child, parent = other }).status, "applied")
        end)

        test.it("allows root placement when listed alongside an item type", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.item_types[3].parent_types = { false, "epic" }
            local h = fixture.board({ declaration = d })
            local epic = steps.create(h, "epic")
            local task = steps.create(h, "task")
            test.eq(steps.one(h, { op = "parent", item = task, parent = epic }).status, "applied")
            test.eq(steps.one(h, { op = "parent", item = task, parent = false }).status, "applied")
            test.is_nil(assert(steps.get(h, task)).item.parent)
        end)

        test.it("keeps a released root item type distinct from top-level placement", function()
            local d = fixture.declaration(fixture.fresh_prefix())
            d.item_types[1].id = "root"
            d.item_types[2].parent_types = { "root" }
            d.item_types[3].parent_types = { false, "root" }
            local h = fixture.board({ declaration = d })
            local parent = steps.create(h, "root")
            local story = steps.create(h, "story", nil, parent)
            test.eq(steps.one(h, { op = "parent", item = story, parent = false }).findings[1].code, "parent_required")
            local task = steps.create(h, "task", nil, parent)
            test.eq(steps.one(h, { op = "parent", item = task, parent = false }).status, "applied")
            assert(h.call("plan_schema", { declaration = { fields = { { code = "extra", form = "text" } } } }))
        end)

        test.it("checks allowed parent types and counts the depth of a moved subtree", function()
            local h = fixture.board()
            local epic = steps.create(h, "epic")
            local story = steps.create(h, "story", nil, epic)
            local chain: { string } = { story }
            for _ = 1, 3 do chain[#chain + 1] = steps.create(h, "task", nil, chain[#chain]) end
            test.eq(steps.one(h, { op = "create", type = "task", parent = chain[4] }).status, "invalid")
            test.eq(steps.one(h, { op = "create", type = "epic", parent = story }).status, "invalid")
            test.eq(steps.one(h, { op = "parent", item = story, parent = chain[2] }).status, "invalid")
            local root = steps.create(h, "task")
            local child = steps.create(h, "task", nil, root)
            test.eq(steps.one(h, { op = "parent", item = root, parent = chain[3] }).status, "invalid")
            test.eq(steps.one(h, { op = "parent", item = root, parent = child }).status, "invalid")
            test.eq(steps.one(h, { op = "parent", item = root, parent = chain[2] }).status, "applied")
            test.eq(rows.scalar("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND item_id = $2 AND path = $3",
                { h.id, child, "/" .. epic .. "/" .. story .. "/" .. chain[2] .. "/" .. root .. "/" .. child .. "/" }), 1)
        end)

        test.it("prepares later ops against descendant paths moved earlier in the command", function()
            local h = fixture.board()
            local root, target = steps.create(h, "task"), steps.create(h, "task")
            local leaf = root
            for _ = 1, 3 do leaf = steps.create(h, "task", nil, leaf) end
            local result = assert(steps.apply(h, {
                { op = "set", item = leaf, values = {} },
                { op = "parent", item = root, parent = target },
                { op = "create", type = "task", parent = leaf },
            }))
            test.eq(result.outcomes[3].status, "invalid")
            test.eq(result.outcomes[3].findings[1].code, "depth")
            test.is_nil(assert(steps.get(h, root)).item.parent)
        end)

        test.it("refuses a subtree beyond 5000 rows and accepts the boundary", function()
            local h = fixture.board()
            local root, target = steps.create(h, "task"), steps.create(h, "task")
            local children: { Map } = {}
            for i = 1, 5000 do children[i] = { op = "create", type = "task", parent = root } end
            local created = steps.apply_batches(h, children)
            local refused = steps.one(h, { op = "parent", item = root, parent = target })
            test.eq(refused.status, "invalid")
            test.eq((refused.findings :: { Map })[1].code, "subtree_too_large")
            local detached = created[#created].item :: string
            test.eq(steps.one(h, { op = "parent", item = detached, parent = false }).status, "applied")
            local accepted, err = steps.apply(h, { { op = "parent", item = root, parent = target } })
            assert(accepted, "moving the 5000-row subtree: " .. steps.detail(err))
            test.eq(accepted.outcomes[1].status, "applied")
            test.eq(rows.scalar("SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND path LIKE $2", { h.id, "/" .. target .. "/" .. root .. "/%" }), 5000)
        end)
    end)
end

return { run = test.run_cases(define) }
