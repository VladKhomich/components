-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local handlers = require("handlers")
local http = require("http")
local test = require("test")

return { run = test.run_cases(function()
    test.describe("Work Templates HTTP errors", function()
        test.it("responds with the native request body read error", function()
            handlers.instantiate()
            test.eq(http.status, 503)
            test.is_false(http.payload.success)
            test.eq(http.payload.kind, errors.UNAVAILABLE)
            test.eq(http.payload.details.code, "request_body_unavailable")
        end)
    end)
end) }
