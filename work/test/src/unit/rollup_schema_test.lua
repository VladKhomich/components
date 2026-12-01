-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Rollup backfill ranges over the item table under the board identity.
local board_repo = require("board_repo")
local schema_repo = require("schema_repo")
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local reindex = require("reindex")
local steps = require("steps")
local database = require("database")
type Map = { [string]: unknown }

local function define()
    test.describe("rollup schemas", function()
        test.it("backfills more than 500 items under the board identity in bounded event ranges", function()
            local h = scoped.board(scoped.admin())
            for _ = 1, 3 do
                local ops: { Map } = {}
                for _ = 1, 200 do ops[#ops + 1] = { op = "create", type = "epic" } end
                local out = assert(steps.apply(h, ops))
                test.is_true(out.applied)
            end
            local epic = fixture.declaration(h.prefix).item_types[1]
            table.insert(epic.fields, "count")
            reindex.hold(h.id)
            reindex.release()
            assert(h.call("apply_schema", { declaration = {
                fields = { { code = "count", type = "rollup", form = "int", of = "children", fn = "count" } },
                item_types = { epic },
            } }))
            steps.wait_for("600 rollup values", function()
                local db = assert(database.open())
                local board = assert(board_repo.get(db, h.id))
                local usage = assert(schema_repo.field_usage(db, h.id))
                db:release()
                return usage[board.model.fields.count.id] == 600
            end)
            local db = assert(database.open())
            local events = assert(h.call("events", { from_seq = 602 }))
            local ranges = 0
            for _, event in ipairs(events.events) do
                if event.type == "kickside.work.events:rollups.recomputed" then
                    local body = event.body
                    if type(body) == "string" then body = require("json").decode(body) end
                    local range = (body :: Map).recompute :: Map
                    local n = assert(fixture.count(db, "SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND item_id > $2 AND item_id <= $3",
                        { h.id, range.after, range.through }))
                    test.is_true(n <= 500)
                    ranges = ranges + 1
                end
            end
            test.eq(ranges, 2)
            test.eq(assert(fixture.count(db, "SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id = $1 AND version <> 1", { h.id })), 0)
            local _, identity_err = db:query("SELECT identity FROM kickside_work_job", {})
            test.not_nil(identity_err)
            db:release()
        end)
    end)
end

return { run = test.run_cases(define) }
