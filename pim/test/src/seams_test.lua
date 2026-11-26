-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local seams = require("seams")
local plugins = require("plugins")

local function define()
    test.describe("seams", function()
        test.it("lists all built-in types without plugin descriptions", function()
            local options = assert(seams.find())
            test.eq(#options, 15)
            for _, entry in ipairs(options) do
                test.is_true(entry.id:find("^kickside%.pim%.types:") ~= nil, entry.id)
            end
        end)

        test.it("reads contributed types and checks from a plugin description", function()
            local description = assert(plugins.load("app:seam_fixture"))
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
            test.eq(assert(seams.load("kickside.pim.types:text")).form, "text")
            for _, id in ipairs({ "app:probe_text_type", "app:probe_check", "kickside.pim.types:missing" }) do
                local value, err = seams.load(id)
                test.is_nil(value, id)
                test.eq(assert(err):details().code, "unknown_type", id)
            end
        end)
    end)
end

return { run = test.run_cases(define) }
