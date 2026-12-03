-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local gateway = require("gateway")
local http_client = require("http_client")
local json = require("json")

return { run = test.run_cases(function()
    test.describe("Work Planning close token", function()
        test.it("returns an authentication error when checking a close token without an actor", function()
            local reply = assert(http_client.request("GET", gateway.url("/test/close-token")))
            test.eq(reply.status_code, 403, reply.body)
            local body = assert(json.decode(reply.body))
            test.eq(body.kind, errors.PERMISSION_DENIED)
            test.eq(body.details.code, "authentication_required")
        end)
    end)
end) }
