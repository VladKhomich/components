-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local registry = require("registry")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local function define()
    test.describe("Work without plugins", function()
        test.it("serves schema, item commands and queries without installed plugin bindings", function()
            test.eq(#assert(contract.find_implementations("kickside.work:plugin")), 0)
            for _, namespace in ipairs({ "kickside.work.agent_queue", "example.shelf", "example.dispatch" }) do
                local entry = registry.get(namespace .. ":definition")
                test.is_nil(entry)
            end
            local admin = scoped.admin()
            local board = scoped.board(admin, fixture.declaration(fixture.fresh_prefix()))
            test.eq(#steps.call(board, "schema_options", {}).plugins, 0)
            test.eq(#assert(admin.call("list_packs", {})).packs, 0)
            local item = steps.create(board, "task", { title = "Standalone item" })
            local page = steps.call(board, "query", { where = { field = "id", op = "eq", value = item } })
            test.eq(#page.items, 1)
            test.eq(page.items[1].values.title, "Standalone item")
        end)
    end)
end

return { run = test.run_cases(define) }
