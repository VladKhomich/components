-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local funcs = require("funcs")
local security = require("security")

local function define()
    test.describe("catalog command order", function()
        test.it("rejects an empty apply batch before checking catalog write access", function()
            local h = fixture.catalog({ bare = true })
            local other = scoped.member()
            local _, denied = other.call("apply", { items = { { product = { sku = "new" }, create = {} } } }, h.id)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local _, invalid = other.call("apply", { items = {} }, h.id)
            test.eq(assert(invalid):kind(), errors.INVALID)
            test.eq((invalid:details() or {}).code, "invalid_request")
        end)

        test.it("returns the committed proposal when public metadata publication is denied", function()
            local h = fixture.catalog({ bare = true })
            local applied = assert(h.call("apply", { items = { { product = { sku = "meta" }, create = {} } } }))
            local product_id = applied.outcomes[1].product_id
            local scope = assert(security.new_scope({ assert(security.policy("app:user")),
                assert(security.policy("app:deny_proposal_meta")) }))
            local executor = funcs.new():with_actor(h.actor):with_scope(scope)
            local _, denied = executor:call("kickside.pim.binding:publish_meta", { thread_id = h.id })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local proposal, err = executor:call("app:pim_call", {
                op = "propose", catalog_id = h.id,
                request = { items = { { product = { id = product_id }, status = "active" } } },
            })
            assert(proposal, tostring(err))
            test.eq(proposal.status, "pending")
            local pending = assert(h.call("list_proposals", {}))
            test.eq(pending.proposals[1].proposal_id, proposal.proposal_id)
        end)
    end)
end

return { run = test.run_cases(define) }
