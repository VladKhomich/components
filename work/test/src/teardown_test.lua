-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local component = require("component")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local funcs = require("funcs")
local retention = require("retention")
local boards = require("boards")

local function define()
    test.describe("teardown", function()
        test.it("keeps the board shell until bounded pages drain its committed rows", function()
            local h, other = fixture.board(), fixture.board()
            local kept = steps.create(other, "task")
            local item = steps.create(h, "task", { labels = { "a", "b" } })
            for first = 1, 205, 50 do
                local ops: { steps.Map } = {}
                for _ = first, math.min(first + 49, 205) do
                    ops[#ops + 1] = { op = "comment", item = item, body = "Owned" }
                end
                local applied = assert(steps.apply(h, ops))
                for _, outcome in ipairs(applied.outcomes :: { steps.Map }) do test.eq(outcome.status, "applied") end
            end
            local db = assert(database.open())
            local dialect = db:type()
            local tx = assert(db:begin())
            local pages, removed = 0, 0
            while true do
                local page = assert(retention.delete_board(tx, dialect, h.id, 100))
                pages, removed = pages + 1, removed + page.deleted
                test.is_true(page.deleted <= 100)
                local board, err = boards.get(tx, h.id, dialect)
                test.is_nil(err)
                if page.success then
                    test.is_false(page.needs_continue)
                    test.is_nil(board)
                    break
                end
                test.is_true(page.needs_continue)
                test.not_nil(board)
                assert(pages < 10, "teardown did not drain the owned rows")
            end
            test.is_true(pages >= 3)
            test.is_true(removed >= 205)
            assert(tx:rollback())
            db:release()

            local deletion = steps.call(h, "delete", {})
            test.is_true(deletion.in_progress)
            steps.deleted(h.id, nil, deletion.job_id :: string)
            test.eq(steps.get(other, kept).item.id, kept)
            local _, again = h.call("delete", {})
            test.eq(assert(again):kind(), errors.PERMISSION_DENIED)
        end)

        test.it("deletes a board for an owner who is a member only, without registry access", function()
            local h = fixture.board()
            steps.create(h, "task")
            local member, id = fixture.user(h, "member")
            steps.call(h, "grant", { subject_id = id, mask = 13 })
            local out, err = member("delete", {})
            assert(out, steps.detail(err))
            local deletion = out :: steps.Map
            steps.deleted(h.id, nil, deletion.job_id :: string)
        end)

        test.it("hands a trusted system delete to Component", function()
            local h = fixture.board()
            steps.create(h, "task")
            local released, err = funcs.call("app:system_delete", { board_id = h.id })
            if err then
                test.eq(err:details().wait_for, "deletion_job")
                local current = assert(component.list_system({ component_ids = { h.id }, limit = 1 }))[1]
                if current then test.not_nil(current.deleting_at) end
            else
                test.is_true(released)
            end
        end)
    end)

    test.describe("public meta", function()
        test.it("publishes counts and generation on the board component after the projection commits", function()
            local h = fixture.board()
            local epic = steps.create(h, "epic", { title = "E" })
            steps.create(h, "story", { title = "S" }, epic)
            local done = steps.create(h, "task", { title = "T" })
            steps.one(h, { op = "delete", item = done })
            local summary
            steps.wait_for_meta(h.id, "public board counts", function()
                local boards = assert(h.call("list", {})).boards
                summary = boards[1]
                return summary.item_count == 2 and summary.status == "ready"
            end, "5s")
            test.eq(summary.board_id, h.id)
            test.eq(summary.key_prefix, h.prefix)
            test.eq(summary.item_count, 2)
            test.eq(summary.open_count, 2)
            test.eq(summary.generation, 1)
            test.eq(summary.status, "ready")
            test.eq(summary.title, "Fixture board")
        end)
    end)
end

return { run = test.run_cases(define) }
