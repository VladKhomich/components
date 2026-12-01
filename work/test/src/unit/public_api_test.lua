-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")

local function define()
    test.describe("public Work API", function()
        test.it("registers request validation and removes the old service namespace", function()
            test.eq(assert(registry.get("kickside.work.read:requests")).kind, "library.lua")
            for _, entry in ipairs(assert(registry.find({}))) do
                local id = tostring(entry.id)
                test.is_nil(id:match("^kickside%.work%.service:"), id)
            end
        end)

        test.it("registers the process engine and failure mapping in the domain", function()
            local flow = assert(registry.get("kickside.work.domain:flow"))
            test.is_nil(flow.data.imports.seams)
            test.is_nil(flow.data.imports.command_types)
            test.not_nil((registry.get("kickside.work.domain:data_error")))
            for _, id in ipairs({ "kickside.work.command:flow", "kickside.work.command:guard", "kickside.work.source:data_error" }) do
                test.eq(#assert(registry.find({ [".id"] = id })), 0, id)
            end
        end)
    end)
end

return { run = test.run_cases(define) }
