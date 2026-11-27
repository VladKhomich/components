-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local types = require("types")
local function define()
    test.describe("command deadlines", function()
        test.it("advertises only the command deadline this module enforces", function()
            test.eq(types.LIMITS.command_deadline_ms, 5000)
            test.is_nil(types.LIMITS.read_deadline_ms)
        end)
    end)
end
return { run = test.run_cases(define) }
