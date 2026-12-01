-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local funcs = require("funcs")
local registry = require("registry")
local security = require("security")
local test = require("test")

local CAPABILITY = "example.cap.consumer:inspection"
local CONSUMER = "example.cap.consumer.binding:inspect"
local PROVIDER = "example.cap.provider.binding:inspection"

local function cases()
    test.describe("Optional inspection capability", function()
        test.it("uses an admitted default and switches off when its grant, binding or contract disappears", function()
            local actor = security.new_actor("capability-test")
            local executor = funcs.new():with_actor(actor):with_scope(assert(security.new_scope({
                assert(security.policy("app:capability_caller")),
            })))

            local function inspect()
                local result, err = executor:call(CONSUMER, { code = "AB-12" })
                return assert(result, tostring(err))
            end

            local initial = inspect()
            test.is_true(initial.available)
            test.eq(initial.label, "Inspection AB-12")
            test.eq(initial.actor, actor:id())

            local changes = assert(registry.snapshot()):changes()
            changes:delete("example.cap.provider.security:inspection_open")
            assert(changes:apply())
            local definition = assert(contract.get(CAPABILITY))
            test.eq(#assert(definition:implementations()), 1)
            test.is_false(inspect().available)

            changes = assert(registry.snapshot()):changes()
            changes:delete(PROVIDER)
            assert(changes:apply())
            local _, absent_default = definition:open()
            test.eq(assert(absent_default):kind(), errors.NOT_FOUND)
            test.is_false(inspect().available)

            changes = assert(registry.snapshot()):changes()
            changes:delete(CAPABILITY)
            assert(changes:apply())
            local _, absent_contract = contract.get(CAPABILITY)
            test.eq(assert(absent_contract):kind(), errors.NOT_FOUND)
            test.is_false(inspect().available)
        end)
    end)
end

return { run = test.run_cases(cases) }
