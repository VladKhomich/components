-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local function define()
    test.describe("job execution boundaries", function()
        test.it("requires ADMIN before starting a rebuild through the catalog contract", function()
            local owner, reader = scoped.member(), scoped.member()
            local h = scoped.catalog(owner)
            fixture.boot(h)
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local before = assert(h.call("get_catalog", {}))
            local result, err = reader.call("rebuild", {}, h.id)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
            test.eq(assert(h.call("get_catalog", {})).last_event_seq, before.last_event_seq)
        end)

    end)
end
return { run = test.run_cases(define) }
