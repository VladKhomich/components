-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")

local function define()
    test.describe("catalog command order", function()
        test.it("rejects an oversized apply batch before checking catalog write access", function()
            local h = fixture.catalog({ bare = true })
            local other = scoped.member()
            local _, denied = other.call("apply", { items = { { product = { sku = "new" }, create = {} } } }, h.id)
            test.eq(assert(denied, "the probe expected a native denial"):kind(), errors.PERMISSION_DENIED)
            local items = {}
            for i = 1, 501 do items[i] = { product = { sku = "item-" .. i }, create = {} } end
            local _, invalid = other.call("apply", { items = items }, h.id)
            test.eq(assert(invalid):kind(), errors.INVALID)
            test.eq((invalid:details() or {}).code, "invalid_request")
        end)


        test.it("returns the committed proposal even when public metadata is unavailable", function()
            local h = fixture.catalog({ bare = true })
            local applied = assert(h.call("apply", { items = { { product = { sku = "meta" }, create = {} } } }))
            local proposal, err = h.call("propose", { items = {
                { product = { id = applied.outcomes[1].product_id }, status = "active" },
            } })
            assert(proposal, tostring(err))
            test.eq(proposal.status, "pending")
            local pending = assert(h.call("list_proposals", {}))
            test.eq(pending.proposals[1].proposal_id, proposal.proposal_id)
        end)
    end)
end

return { run = test.run_cases(define) }
