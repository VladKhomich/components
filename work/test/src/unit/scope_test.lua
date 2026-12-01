-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local security = require("security")

local function denied(err: unknown, what: string)
    test.not_nil(err, what)
    test.eq((err :: error):kind(), errors.PERMISSION_DENIED, what .. ": " .. tostring(err))
end

local function define()
    test.describe("module discovery", function()
        test.it("refuses private Work callbacks in the process scope without the platform wildcard", function()
            local actor = assert(security.new_actor("system:work-test.unrelated-process", {}))
            local scope = assert(security.named_scope("wippy.security:process"))
                :without(assert(security.policy("wippy.security:general")))
            local executor = assert(funcs.new():with_actor(actor):with_scope(scope))
            for _, id in ipairs({
                "kickside.work.command:publish_meta",
                "kickside.work.jobs:plugins", "kickside.work.jobs:plugins_batch",
                "kickside.work.jobs:owner", "kickside.work.persist:projection",
                "kickside.work.binding:projection_committed", "kickside.work.binding:delete_func",
            }) do
                local out, err = executor:call("app:work_call", {
                    op = "direct", request = { target = id, input = {} },
                })
                test.is_nil(out, id)
                denied(err, id)
                test.neq("allow", scope:evaluate(actor, "funcs.call", id), id)
            end
            test.neq("allow", scope:evaluate(actor, "work.meta.publish", "kickside.work.command:publish_meta"))
        end)
    end)
end

return { run = test.run_cases(define) }
