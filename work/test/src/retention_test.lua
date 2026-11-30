-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")

local function define()
    test.describe("prefix retention", function()
        test.it("frees both prefixes of a deleted board for new boards to claim", function()
            local holder = fixture.board()
            local original, renamed = holder.prefix, fixture.fresh_prefix()
            steps.call(holder, "apply_schema", { declaration = fixture.declaration(renamed) })
            local first, second = fixture.board(), fixture.board()
            for _, prefix in ipairs({ original, renamed }) do
                local result, err = first.call("apply_schema", { declaration = fixture.declaration(prefix) })
                test.is_nil(result)
                test.eq(assert(err):details().code, "key_prefix_taken")
            end

            local deletion = steps.call(holder, "delete", {})
            local job_id = assert(deletion.job_id) :: string
            steps.wait_for_job(job_id, function(job): boolean
                return job.status == "done" or job.status == "dead" or job.status == "cancelled"
            end)
            steps.retention_sweep()

            steps.call(first, "apply_schema", { declaration = fixture.declaration(original) })
            steps.call(second, "apply_schema", { declaration = fixture.declaration(renamed) })
            local item = steps.create(first, "task", { title = "Reclaimed" })
            local found = steps.call(first, "get", { item = { key = original .. "-1" } })
            test.eq(found.item.id, item)
            local result, err = second.call("apply_schema", { declaration = fixture.declaration(original) })
            test.is_nil(result)
            test.eq(assert(err):details().code, "key_prefix_taken")
        end)
    end)
end

return { run = test.run_cases(define) }
