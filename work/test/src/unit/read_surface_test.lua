-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local registry = require("registry")

local function define()
    test.describe("board read surfaces", function()
        test.it("registers separate private schema, item and board readers without command dependencies", function()
            local policy = assert(registry.get("kickside.work.security:module_access"))
            for _, name in ipairs({ "schema", "items", "boards" }) do
                local id = "kickside.work.read:" .. name
                test.eq(assert(registry.get(id)).kind, "library.lua")
                for _, resource in ipairs(policy.data.policy.resources) do
                    test.is_true(resource ~= id, id .. " is internal to Work")
                end
            end
            for _, name in ipairs({ "reader", "transitions", "cross_board", "consumer_schema", "items", "schema", "boards" }) do
                local entries = assert(registry.find({ [".id"] = "kickside.work.read:" .. name }))
                for _, entry in ipairs(entries) do
                    test.is_true(name ~= "reader", "the combined reader is removed")
                    for _, imported in pairs(entry.data.imports or {}) do
                        test.is_nil(string.match(imported, "^kickside%.work%.command:"))
                    end
                end
            end
        end)
    end)
end

return { run = test.run_cases(define) }
