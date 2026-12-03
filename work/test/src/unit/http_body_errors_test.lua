-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local registry = require("registry")

local function request(body: string?)
    local handler = assert(registry.get("kickside.work.api:create"))
    local data = handler.data
    data.modules = { "json", "security" }
    data.imports.http = "app:work_http_body_fixture"
    data.method = "probe"
    data.source = "local function load_handlers()\n" .. data.source .. [[

end
return { probe = function(input)
    return require("http").capture(load_handlers().create, input.body)
end }
]]

    local target = "app:work_http_body_probe"
    local changes = assert(registry.snapshot()):changes()
    changes:create({ id = target, kind = handler.kind, data = data })
    assert(changes:apply())
    local reply, err = funcs.call(target, { body = body })
    local cleanup = assert(registry.snapshot()):changes()
    cleanup:delete(target)
    assert(cleanup:apply())
    return assert(reply, err)
end

return { run = test.run_cases(function()
    test.describe("Work HTTP request bodies", function()
        test.it("responds with the native body read failure", function()
            local response = request(nil)

            test.eq(response.status, 504)
            test.eq(response.body.kind, errors.TIMEOUT)
            test.eq(response.body.details.code, "body_read_timeout")
        end)

        test.it("responds with invalid_json for a malformed body", function()
            local response = request("{")

            test.eq(response.status, 400)
            test.eq(response.body.kind, errors.INVALID)
            test.eq(response.body.details.code, "invalid_json")
        end)
    end)
end) }
