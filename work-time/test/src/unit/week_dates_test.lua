-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local cursor = require("cursor")
local windows = require("windows")
local time = require("time")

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
end) }
