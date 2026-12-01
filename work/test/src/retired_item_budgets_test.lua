-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test=require("test")
local fixture=require("fixture")
local steps=require("steps")
local clock=require("clock")
local function define()
    test.describe("retired items, protected reads and projection budgets",function()
        test.it("settles an enrolled timer after permanent retirement", function()
            local declaration = fixture.declaration(fixture.fresh_prefix())
            declaration.fields[#declaration.fields + 1] = { code = "due", form = "time" }
            local fields = declaration.item_types[3].fields
            fields[#fields + 1] = "due"
            declaration.processes[1].states[1].timers = {
                { id = "sla", at_field = "due", ["then"] = { emit = "sla.breached" } },
            }
            local h = fixture.board({ declaration = declaration })
            local due = clock.timestamp(time.now():add(15 * time.SECOND))
            local item = steps.create(h, "task", { due = due })
            local job = steps.board_job(h.id, "kickside.work.jobs:process")
            test.eq(steps.one(h, { op = "delete", item = item }).status, "applied")
            steps.purge(h, item)
            test.is_true(clock.timestamp(time.now()) < due, "retirement completes before the enrolled timer is due")
            steps.wait_for_job(job, function(status): boolean return status.status == "done" end)
            for _, event in ipairs(steps.events(h)) do
                test.neq(event.type, "kickside.work.events:timer.fired")
            end
        end)
    end)
end
return {run=test.run_cases(define)}
