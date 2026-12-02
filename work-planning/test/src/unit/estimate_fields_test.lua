-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local board = require("board")
local contract = require("contract")

return { run = test.run_cases(function()
    test.describe("Work Time estimate discovery", function()
        for _, stage in ipairs({ "get", "open" }) do
            test.it("returns permission denied from contract " .. stage, function()
                local denied = errors.new({ kind = errors.PERMISSION_DENIED, message = "estimate fields grant denied" })
                contract[stage .. "_error"] = denied
                local fields, err = board.estimates("board")
                contract[stage .. "_error"] = nil
                test.is_nil(fields)
                test.eq(err, denied)
            end)

            test.it("reports unavailable estimates when contract " .. stage .. " returns not found", function()
                contract[stage .. "_error"] = errors.new({ kind = errors.NOT_FOUND, message = "estimate fields unavailable" })
                local fields, err = board.estimates("board")
                contract[stage .. "_error"] = nil
                test.is_nil(fields)
                test.is_nil(err)
            end)
        end
    end)
end) }
