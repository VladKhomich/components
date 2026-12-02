-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Regional membership rows in the generated set table.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local tables = require("tables")

local definition = fixture.regional_workflow

local function define()
    test.describe("regional follow migration", function()
        test.it("indexes one regional membership per restorable item and tracks its life", function()
            local h = fixture.board({ declaration = definition() })
            local item = steps.create(h, "task")
            local name = tables.names(h.id).set
            local function members(life: string): integer
                local db = assert(database.open())
                local rows = assert(db:query("SELECT item_id FROM " .. name .. " WHERE col = $1 AND value_key = $2",
                    { "region_" .. life .. ":review", "task" }))
                db:release()
                if #rows > 0 then test.eq(rows[1].item_id, item) end
                return #rows
            end
            local function lifecycle(op: string)
                test.eq(steps.one(h, { op = op, item = item }).status, "applied")
                assert(h.call("settle", {}))
            end

            test.eq(steps.one(h, { op = "transition", item = item, transition = "start" }).status, "applied")
            assert(h.call("settle", {}))
            test.eq(members("live"), 1)
            lifecycle("delete")
            test.eq(members("live"), 0)
            test.eq(members("trashed"), 1)
            lifecycle("restore")
            test.eq(members("live"), 1)
            test.eq(members("trashed"), 0)
            lifecycle("delete")
            steps.purge(h, item)
            test.eq(members("trashed"), 0)
        end)
    end)
end

return { run = test.run_cases(define) }
