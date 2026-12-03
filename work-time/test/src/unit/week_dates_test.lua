-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local cursor = require("cursor")
local windows = require("windows")
local time = require("time")
local registry = require("registry")

return { run = test.run_cases(function()
    test.describe("Work Time week dates", function()
        test.it("returns native parse errors for malformed week dates", function()
            local date = "2026-02-30"
            local _, expected = time.parse("2006-01-02", date)
            test.not_nil(expected)
            local week, week_err = windows.monday(date)
            local shifted, shift_err = windows.shift(date, 1)
            test.is_nil(week)
            test.is_nil(shifted)
            test.eq(week_err:kind(), expected:kind())
            test.eq(week_err:message(), expected:message())
            test.eq(shift_err:kind(), expected:kind())
            test.eq(shift_err:message(), expected:message())
        end)

        test.it("rejects a continuation with a malformed week date", function()
            local context = "week-report-test"
            local token = assert(cursor.seal({ person = "person", day = "2026-02-30" }, context))
            local position, err = cursor.open(token, context)
            test.is_nil(position)
            test.not_nil(err)
            test.eq(err:kind(), errors.INVALID)
            test.eq(err:details().code, "invalid_query")
        end)
    end)

    test.describe("Work Time cursor encryption key", function()
        local key = "kickside.work.time:encryption_key_variable"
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
            local token, seal_err = cursor.seal({ person = "person", day = "2026-02-28" }, "key-test")
            test.is_nil(seal_err)
            test.eq(assert(cursor.open(assert(token), "key-test")).day, "2026-02-28")

            local missing = assert(registry.get(key))
            test.eq(missing.kind, "env.variable")
            test.eq(missing.data.default, "ENCRYPTION_KEY")
            local policy = assert(registry.get("kickside.work.time.security:secret_key_access"))
            test.eq(policy.data.policy.resources[2], "ENCRYPTION_KEY")
            original = assert(registry.get(key))
            missing.data.default = "WORK_TIME_TEST_MISSING_ENCRYPTION_KEY"
            local changes = assert(registry.snapshot()):changes()
            changes:update(missing)
            assert(changes:apply())

            local position, err = cursor.open(assert(token), "key-test")
            test.is_nil(position)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "cursor_unavailable")
        end)
    end)
end) }
