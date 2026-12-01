-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local security = require("security")
local fixture = require("fixture")
local scoped = require("scoped")

local function define()
    test.describe("Work hardening regressions", function()
        test.it("keeps native named-scope dependency conditions in principal resolution", function()
            local _, native = security.named_scope("app:no_such_holder")
            local h=fixture.board()
            local _, err=h.call("direct",{target="kickside.work.read:resolve_principal",input={groups={"app:no_such_holder"},validate_only=true}})
            test.not_nil(err)
            if native then test.eq(err:kind(),native:kind());test.eq(err:retryable(),native:retryable())
            else test.eq(err:details().code,"access_group_missing") end
        end)

        test.it("denies member calls to private board metadata publication", function()
            local h = scoped.board(scoped.admin())
            local member = scoped.member()
            local out, err = member.call("direct", { target = "kickside.work.command:publish_meta", input = { thread_id = h.id } })
            test.is_nil(out); test.not_nil(err)
        end)
    end)
end

return { run = test.run_cases(define) }
