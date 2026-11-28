-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local contract = require("contract")
local member_scope = require("member_scope")
local fixture=require("fixture")
local funcs=require("funcs")
local security=require("security")
local registry=require("registry")
local scoped=require("scoped")
local function define()
    test.describe("permanent product subject retirement",function()
        test.it("keeps active release and reusable term subjects through a sweep", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local product = assert(h.call("get", { product = { sku = "RDG-moss-40" } })).product
            local released = assert(h.call("release", { items = {
                { product = { id = product.product_id }, expect_version = product.version, channels = { "web" } },
            } })).outcomes[1]
            test.eq(released.outcome, "released")
            local term = { vocabulary = "colors", code = "clay" }
            assert(h.call("apply", { items = { { term = term, retired = true } } }))
            local definition = assert(contract.get("kickside.core:threads"))
            local scoped = assert(assert(definition:with_actor(h.actor)):with_scope(assert(member_scope.resolve(h.actor))))
            local threads = assert(scoped:open())
            local subject = { thread_id = h.id, subject = "t:colors:clay" }
            local retired = tonumber(assert(threads:find(subject)).subject_version)
            test.not_nil(retired)
            test.is_true(assert(fixture.retain()).success)
            test.eq(assert(h.call("get_release", { release_id = released.release_id })).release.release_id, released.release_id)
            local reused = assert(h.call("apply", { items = { { term = term, labels = { en = "Reused" }, retired = false } } }))
            test.eq(reused.outcomes[1].outcome, "updated")
            test.eq(tonumber(assert(threads:find(subject)).subject_version), retired + 1)
        end)
        test.it("keeps retirement authority exclusively in the exact-class retention owner scope",function()
            local policy=assert(security.policy("kickside.pim.security:subject_retirement"))
            local actor=security.new_actor("probe",{})
            test.eq(policy:evaluate(actor,"threads.subjects.retire","pim.catalog"),"allow")
            test.eq(policy:evaluate(actor,"threads.subjects.retire","work.board"),"undefined")
            local entry=assert(registry.get("kickside.pim.security:subject_retirement"))
            test.is_true(entry.meta.private);test.is_true(entry.meta.service_only)
            local members=assert(security.named_scope("kickside.security.groups:members"))
            test.is_false(members:contains("kickside.pim.security:subject_retirement"))
            local owner=assert(registry.get("kickside.pim.jobs:owner"))
            local found=false
            for _,id in ipairs(owner.data.security.policies) do if id=="kickside.pim.security:subject_retirement" then found=true end end
            test.is_true(found)
            local member=scoped.member()
            local h=scoped.catalog(member)
            local executor=funcs.new():with_actor(member.actor):with_scope(member.scope:with(assert(security.policy("app:retirement_probe_call"))))
            local out,err=executor:call("app:retirement_member_call",{catalog_id=h.id})
            test.is_nil(out);test.not_nil(err);test.eq(err:kind(),errors.PERMISSION_DENIED)
            test.not_nil(tostring(err):find("subject retirement denied",1,true),tostring(err))
        end)
    end)
end
return {run=test.run_cases(define)}
