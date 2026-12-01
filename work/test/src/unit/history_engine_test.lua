-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Projection row decoding and fold idempotence under redelivery.
local board_repo = require("board_repo")
local row_checks = require("row_checks")
local test = require("test")
local json = require("json")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local codec = require("codec")
local board_fold = require("board_fold")

local function define()
    test.describe("projection row decoding", function()
        test.it("returns malformed compiled snapshots as native row errors", function()
            for _, raw in ipairs({ "42", "{}", '{"fields":false,"item_types":[],"relation_types":[],"processes":[]}' }) do
                local board, err = codec.compiled(raw)
                test.is_nil(board)
                test.not_nil(err)
                test.eq(err:kind(), errors.INTERNAL)
                test.eq(err:details().code, "row_corrupt")
            end
        end)
        test.it("preserves the native error kind for malformed item documents", function()
            local row = {
                board_id = "board", item_id = "item", type = "task", state = "open", category = "started",
                path = "/item/", life = "live", created_at = "2026-01-01T00:00:00Z", updated_at = "2026-01-01T00:00:00Z",
                number = 1, process_generation = 1, visit = 1, version = 1, created_seq = 2, updated_seq = 2,
                document = "{broken", findings = "{}", process_data = "{}",
            }
            local _, source = json.decode(row.document)
            local out, err = codec.item(row)
            test.is_nil(out)
            test.not_nil(err)
            test.eq(err:kind(), source:kind())
            test.eq(err:details().code, "row_corrupt")
            row.document = "{}"
            local decoded, decode_err = codec.item(row)
            test.is_nil(decode_err)
            test.not_nil(decoded)
        end)
    end)

    test.describe("fold", function()
        test.it("treats a replayed projection batch as already folded and writes each change row once", function()
            local h = fixture.board()
            local epic = steps.create(h, "epic", { title = "E" })
            local story = steps.create(h, "story", { title = "S", estimate = 2 }, epic)
            steps.one(h, { op = "set", item = story, values = { estimate = 3 } })
            steps.one(h, { op = "link", item = story, type = "relates", target = { item = epic } })
            steps.one(h, { op = "comment", item = story, body = "hi" })
            steps.one(h, { op = "delete", item = epic })
            local page = assert(h.call("events", {}))
            local rows = page.events
            local db = assert(database.open())
            local items_before = assert(db:query("SELECT item_id, version, updated_seq, life FROM kickside_work_item WHERE board_id = $1 ORDER BY item_id", { h.id }))
            local changes_before = row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id })
            local board_before = assert(board_repo.get(db, h.id))
            local tx = assert(db:begin())
            local events = {}
            for _, r in ipairs(rows) do events[#events + 1] = { seq = r.seq, type = r.type, body = r.body } end
            local _, err = board_fold.fold(tx, db:type(), 100, h.id, events, math.tointeger(tonumber(rows[#rows].seq)) :: integer, 5000)
            test.is_nil(err)
            tx:commit()
            local items_after = assert(db:query("SELECT item_id, version, updated_seq, life FROM kickside_work_item WHERE board_id = $1 ORDER BY item_id", { h.id }))
            local board_after = assert(board_repo.get(db, h.id))
            db:release()
            test.eq((json.encode(items_after)), (json.encode(items_before)))
            test.eq(row_checks.scalar("SELECT COUNT(*) AS n FROM kickside_work_change WHERE board_id = $1", { h.id }), changes_before)
            test.is_true(changes_before > 0)
            test.eq(board_after.counter, board_before.counter)
            test.eq(board_after.applied_seq, board_before.applied_seq)
        end)
        test.it("stops at its row budget and reports where", function()
            local h = fixture.board()
            local ops = {}
            for i = 1, 10 do ops[i] = { op = "create", type = "task", values = { title = "T" .. i } } end
            assert(steps.apply(h, ops))
            local page = assert(h.call("events", {}))
            local rows = page.events
            local db = assert(database.open())
            local tx = assert(db:begin())
            local events = {}
            for _, r in ipairs(rows) do
                local body = r.body
                if type(body) == "string" then body = json.decode(body) end
                if body.compiled then body.compiled.key_prefix = fixture.fresh_prefix() end
                events[#events + 1] = { seq = r.seq, type = r.type, body = body }
            end
            local folded, err = board_fold.fold(tx, db:type(), 100, (require("uuid").v4()), events, math.tointeger(tonumber(rows[#rows].seq)) :: integer, 3)
            tx:rollback()
            db:release()
            test.is_nil(err, steps.detail(err))
            test.eq(folded.last_seq, math.tointeger(tonumber(rows[2].seq)))
        end)
    end)
end

return { run = test.run_cases(define) }
