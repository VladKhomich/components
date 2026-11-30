-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local registry = require("registry")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local test = require("test")

local EXTENSION_CONTRACTS = {
    "plugin", "guard", "operand", "schema_provider", "scope", "search_resolver", "transition_preparer",
}

local function define()
    test.describe("Work without plugins", function()
        test.it("registers no bindings for any Work extension contract", function()
            local unexpected = {}
            for _, name in ipairs(EXTENSION_CONTRACTS) do
                local id = "kickside.work:" .. name
                assert(contract.get(id))
                local bindings = assert(contract.find_implementations(id))
                if #bindings > 0 then
                    table.sort(bindings)
                    table.insert(unexpected, id .. ": " .. table.concat(bindings, ", "))
                end
            end
            test.eq(table.concat(unexpected, "\n"), "")
            for _, name in ipairs({ "board", "view", "packs" }) do
                local id = "kickside.work:" .. name
                local bindings = assert(contract.find_implementations(id))
                test.eq(#bindings, 1, id)
                test.not_nil(bindings[1]:match("^kickside%.work%.binding:"), id)
            end
        end)

        test.it("serves schema, item commands and queries without installed plugin bindings", function()
            for _, namespace in ipairs({ "kickside.work.agent_queue", "example.shelf", "example.dispatch" }) do
                local entry = registry.get(namespace .. ":definition")
                test.is_nil(entry)
            end
            local admin = scoped.admin()
            local board = scoped.board(admin, fixture.declaration(fixture.fresh_prefix()))
            test.eq(#steps.call(board, "schema_options", {}).plugins, 0)
            local packs = {}
            for _, pack in ipairs(assert(admin.call("list_packs", {})).packs) do
                packs[pack.id] = pack
                for _, dependency in ipairs(pack.plugins or {}) do
                    test.is_false(dependency.installed, dependency.plugin)
                end
            end
            test.not_nil(packs["app.pack_catalog:kanban_pack"])
            local pipeline = assert(packs["app.pack_catalog:pipeline_pack"])
            test.eq(pipeline.plugins[1].plugin, "app:schema_template")
            local item = steps.create(board, "task", { title = "Standalone item" })
            local page = steps.call(board, "query", { where = { field = "id", op = "eq", value = item } })
            test.eq(#page.items, 1)
            test.eq(page.items[1].values.title, "Standalone item")
        end)
    end)
end

return { run = test.run_cases(define) }
