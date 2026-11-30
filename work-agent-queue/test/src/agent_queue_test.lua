-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local actors = require("actors")
local security = require("security")

local function catalog(actor: security.Actor, scope: security.Scope)
    local caller = assert(security.policy("app:catalog_fixture_call"))
    return funcs.new():with_actor(actor):with_scope(scope:with(caller)):call("app:catalog")
end

local function define()
    test.describe("Work Agent Queue plugin", function()
        test.it("ships no unrestricted user policy in the harness", function()
            test.is_nil((security.policy("app:user")))
        end)

        test.it("advertises its queue through the Work board catalog for an installed member", function()
            local member = actors.member()
            local listing = assert(catalog(member, actors.scope(member)))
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
            test.not_nil((catalog(actor, actors.scope(actor))))
            test.eq(actors.remove_membership(actor), 1)
            local scope = actors.scope(actor)
            test.is_false(scope:evaluate(actor, "contract.get", "kickside.work:board") == "allow")
            local listing, err = catalog(actor, scope)
            test.is_nil(listing)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
        end)
    end)
end

return { run = test.run_cases(define) }
