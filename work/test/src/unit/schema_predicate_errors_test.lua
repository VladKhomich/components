-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local schema = require("schema")
local steps = require("steps")
local types = require("types")

return { run = test.run_cases(function()
    test.describe("Work process predicate inspection", function()
        for _, location in ipairs({ "gate release", "transition" }) do
            test.it("returns an inspection error from an unchanged " .. location, function()
                local predicate: types.JsonObject = { field = "state", op = "eq", value = "ready" }
                for _ = 1, 16 do predicate = { ["not"] = predicate } end

                local process: types.ProcessDecl = { id = "delivery", initial = "ready",
                    states = { { id = "ready", category = "unstarted" }, { id = "done", category = "completed" } },
                    transitions = { { id = "finish", from = { "ready" }, to = "done" } } }
                if location == "gate release" then
                    process.states[2].kind = "gate"
                    process.states[2].release_when = { when = predicate }
                else
                    assert(process.transitions)[1].when = predicate
                end
                local declaration: types.Declaration = { key_prefix = "TEST", processes = { process } }
                local function allow() return nil end
                local checks: types.PluginChecks = { field_types = {}, guards = allow,
                    inactive_type = function() error("unexpected plugin field") end,
                    preparers = allow, scope = allow, predicate = allow }
                local defaults = steps.policy_defaults()
                local previous = assert(schema.compile(nil, declaration, 1, {}, checks, defaults))

                local compiled, err = schema.compile(previous, declaration, 2, {}, checks, defaults)

                test.is_nil(compiled)
                test.eq(assert(err):kind(), errors.INVALID)
                test.eq(err:details().code, "invalid_predicate")
            end)
        end
    end)
end) }
