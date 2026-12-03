-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local cursor = require("cursor")
local registry = require("registry")
local test = require("test")

local KEY = "kickside.work:encryption_key_variable"

return { run = test.run_cases(function()
    test.describe("Work cursor encryption key", function()
        local original: registry.Entry?
        test.after_each(function()
            if original then
                local changes = assert(registry.snapshot()):changes()
                changes:update(original)
                assert(changes:apply())
                original = nil
            end
        end)

        test.it("opens cursors with the declared key and reports an unavailable key", function()
            local token, seal_err = cursor.seal("position", "key-test")
            test.is_nil(seal_err)
            test.eq(assert(cursor.open(assert(token), "key-test")), "position")

            local missing = assert(registry.get(KEY))
            test.eq(missing.kind, "env.variable")
            test.eq(missing.data.default, "ENCRYPTION_KEY")
            local policy = assert(registry.get("kickside.work.security:secret_key_access"))
            test.eq(policy.data.policy.resources[2], "ENCRYPTION_KEY")
            original = assert(registry.get(KEY))
            missing.data.default = "WORK_TEST_MISSING_ENCRYPTION_KEY"
            local changes = assert(registry.snapshot()):changes()
            changes:update(missing)
            assert(changes:apply())

            local value, err = cursor.open(assert(token), "key-test")
            test.is_nil(value)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "cursor_unavailable")
        end)
    end)
end) }
