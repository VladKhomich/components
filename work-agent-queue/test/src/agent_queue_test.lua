-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local contract = require("contract")
local actors = require("actors")
local security = require("security")

local function list_as(actor: security.Actor)
    local definition = assert(contract.get("kickside.work:board"))
    local bound = assert(definition:with_actor(actor))
    local scoped = assert(bound:with_scope(actors.scope(actor)))
    local board, err = scoped:open()
    if not board then return nil, err end
    return board:list_packs({})
end

local function define()
    test.describe("Work Agent Queue plugin", function()
        test.it("ships no unrestricted user policy in the harness", function()
            test.is_nil((security.policy("app:user")))
        end)

        test.it("advertises its queue through the Work board catalog for an installed member", function()
            local listing = assert(list_as(actors.member()))
            local count = 0
            for _, pack in ipairs(listing.packs) do
                if pack.id == "kickside.work.agent_queue:pack" then
                    count = count + 1
                    test.eq(pack.title, "Agent Queue")
                    test.eq(pack.version, "1.0.0")
                    test.is_nil(pack.problem)
                    test.eq(#assert(pack.requires), 0)
                end
            end
            test.eq(count, 1)
        end)

        test.it("refuses the catalog after the member's sourced role is removed", function()
            local actor = actors.member()
            test.not_nil((list_as(actor)))
            test.eq(actors.remove_membership(actor), 1)
            local listing, err = list_as(actor)
            test.is_nil(listing)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
        end)
    end)
end

return { run = test.run_cases(define) }
