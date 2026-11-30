-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local work = require("work")
local security = require("security")

local function define()
    test.describe("Work Agent Queue plugin", function()
        test.it("ships no unrestricted user policy in the harness", function()
            test.is_nil((security.policy("app:user")))
        end)

        test.it("advertises its queue through the Work board catalog", function()
            local board = assert(work.board())
            local listing = assert(board:list_packs({}))
            local count = 0
            for _, pack in ipairs(listing.packs) do
                if pack.id == "kickside.work.agent_queue:pack" then
                    count = count + 1
                    test.eq(pack.title, "Agent Queue")
                    test.eq(pack.version, "1.0.0")
                    test.is_nil(pack.problem)
                    test.eq(#assert(pack.requires), 0)
                end
            end
            test.eq(count, 1)
        end)
    end)
end

return { run = test.run_cases(define) }
