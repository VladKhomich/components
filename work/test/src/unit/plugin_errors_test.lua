-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local catalog = require("catalog")
local guards = require("guards")
local types = require("types")

local outage = errors.new({ kind = errors.INTERNAL, retryable = true,
    message = "plugin host failed", details = { code = "plugin_host_failure" } })

local function check_error(err: error?)
    local failure = assert(err)
    test.eq(failure:kind(), outage:kind())
    test.eq(failure:details().code, outage:details().code)
    test.eq(failure:retryable(), outage:retryable())
end

return { run = test.run_cases(function()
    test.describe("Work plugin errors", function()
        test.it("returns a describe failure during guard validation and evaluation", function()
            local guard = "app:guard_probe"
            local compiled = { plugins = { { use = "app:plugin_probe" } },
                processes = { { states = { { invariants = { guard } } } } } } :: types.Compiled
            local board = { compiled = compiled } :: types.Board
            local load = catalog.load
            catalog.load = function() return nil, outage end
            local validation_err = guards.validate(compiled)
            local allowed, findings, evaluation_err = guards.evaluate(board, {} :: types.Item, nil, { guard })
            catalog.load = load

            check_error(validation_err)
            check_error(evaluation_err)
            test.is_false(allowed)
            test.is_nil(findings)
            test.is_nil(assert(board.guard_declarations).app)
        end)

        test.it("treats an uninstalled plugin as absent during guard validation", function()
            local compiled = { plugins = { { use = "app:plugin_probe" } },
                processes = { { states = { { invariants = { "app:guard_probe" } } } } } } :: types.Compiled
            local load = catalog.load
            catalog.load = function() return nil, errors.new({ kind = errors.INVALID, message = "plugin missing",
                details = { code = "unknown_plugin" } }) end
            local err = guards.validate(compiled)
            catalog.load = load

            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(err:details().code, "plugin_seam_unowned")
        end)
    end)
end) }
