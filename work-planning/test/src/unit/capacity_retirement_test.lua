-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Planning capacity retirement: the stored capacity row is drained when its sprint or attachment leaves.
local test = require("test")
local scoped = require("scoped")
local steps = require("steps")
local capacity_repo = require("capacity_repo")
local planning_db = require("planning_db")
local capacity_board = require("capacity_board")

local PLUGIN = capacity_board.PLUGIN
local report = capacity_board.report
local board = capacity_board.board
local capacity = capacity_board.capacity
local caught_up = capacity_board.caught_up

local function stored(attachment, sprint)
    return assert(planning_db.with_db(function(db)
        return capacity_repo.get(db, attachment, sprint)
    end))
end

local function define()
    test.describe("Planning capacity retirement", function()
        test.it("retires capacity after the installed sweep purges a sprint", function()
            local h = board(scoped.admin())
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 0, tombstone_days = 30 } } }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local id = capacity(h, sprint, "points")
            test.eq(steps.one(h, { op = "delete", item = sprint }).status, "applied")
            steps.wait_for("component." .. h.id, "sprint purge", function(): boolean
                local page = steps.call(h, "query", {
                    include_trashed = true, where = { field = "id", op = "eq", value = sprint },
                })
                return #page.items == 0
            end)
            caught_up(h)
            test.is_nil(stored(id, sprint).version)
        end)

        test.it("retires capacity when its sprint moves to another board", function()
            local admin = scoped.admin()
            local source, target = board(admin), board(admin)
            local sprint = steps.create(source, "sprint", { planning_name = "Sprint" })
            local id = capacity(source, sprint, "points")
            local started = assert(source.call("move", { item = sprint, to_board = target.id, key = "move-capacity",
                map = { type = {}, state = {}, fields = {}, relations = {} } }))
            steps.wait_for_job(started.job_id, true)
            test.eq(steps.call(source, "move_status", { move_id = started.move_id }).status, "done")
            caught_up(source)
            test.is_nil(stored(id, sprint).version)
        end)

        test.it("drains the deleted attachment without changing another board's capacity", function()
            local admin = scoped.admin()
            local h, other = board(admin), scoped.board(admin)
            assert(other.call("apply_schema", { declaration = { plugins = { { use = PLUGIN } } } }))
            local sprint = steps.create(h, "sprint", { planning_name = "Sprint" })
            local other_sprint = steps.create(other, "sprint", { planning_name = "Another sprint" })
            local id = capacity(h, sprint, "points")
            capacity(other, other_sprint, "minutes")
            local refused, err = other.call("apply_schema", { declaration = { plugins = {} } })
            test.is_nil(refused)
            test.eq(assert(err):details().code, "migration_required")
            local deletion = steps.call(h, "delete", {})
            steps.wait_for_job(deletion.job_id)
            steps.wait_for("component." .. id, "Planning attachment cleanup", function(): boolean
                return stored(id, sprint).version == nil
            end)
            local held = assert(report(admin, "check_capacity", { board_id = other.id, sprint_id = other_sprint }))
            test.eq(held.version, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
