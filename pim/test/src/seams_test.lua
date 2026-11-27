-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local contract = require("contract")
local plugin_shape = require("plugin_shape")

local function define()
    test.describe("seams", function()
        test.it("lists all built-in types without plugin descriptions", function()
            local h = fixture.catalog({ bare = true })
            local options = assert(h.call("schema_options", {}))
            local count = 0
            for _, entry in ipairs(options.types) do
                if entry.id:find("^kickside%.pim%.types:") then count = count + 1 end
            end
            test.eq(count, 15)
        end)

        test.it("reads contributed types and checks from a plugin description", function()
            local binding = assert(assert(contract.get("kickside.pim:plugin")):open("app:seam_fixture"))
            local description = assert(plugin_shape.describe("app:seam_fixture", assert(binding:describe({}))))
            local types_by_id = {}
            for _, entry in ipairs(description.types) do types_by_id[entry.id] = entry end
            local text = assert(types_by_id["app:probe_text_type"])
            test.eq(text.form, "text")
            test.eq(#assert(text.indexes), 2)
            test.is_nil(text.target)
            test.is_nil(text.config_schema)
            test.is_nil(text.functions)
            local ref = assert(types_by_id["app:probe_term_type"])
            test.eq(ref.target, "term")
            test.is_nil(ref.indexes)
            local code = assert(types_by_id["app:probe_code_type"])
            test.eq(assert(code.config_schema).type, "object")
            test.eq(code.functions, "app:probe_code_functions")
            for _, check in ipairs(description.checks) do
                if check.id == "app:probe_check" then
                    test.eq(check.revision, 1)
                    return
                end
            end
            error("missing declared check")
        end)

        test.it("keeps the built-in registry reader scoped to PIM types", function()
            local h = fixture.catalog({ bare = true })
            for _, id in ipairs({ "app:probe_text_type", "app:probe_check", "kickside.pim.types:missing" }) do
                local result, err = h.call("plan_schema", { declaration = { aspects = { { namespace = "test", attributes = {
                    { code = "value", type = id },
                } } } } })
                test.is_nil(result)
                test.eq(assert(err):details().code,
                id == "kickside.pim.types:missing" and "unknown_type" or "plugin_seam_unowned", id)
            end
        end)
    end)
end

return { run = test.run_cases(define) }
