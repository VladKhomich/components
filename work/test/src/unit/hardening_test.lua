-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local security = require("security")
local actors = require("actors")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")
local operations = require("operations")
local uuid = require("uuid")

local declaration = operations.visibility_declaration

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

        test.it("rechecks frozen source visibility before any deferred import", function()
            local admin=scoped.admin()
            local h=scoped.board(admin,declaration())
            local target=scoped.board(admin,declaration())
            local call,member_id=fixture.user(h, "member", "app:hardening_probe_call")
            assert(h.call("grant",{subject_id=member_id,mask=7}))
            assert(target.call("grant",{subject_id=member_id,mask=3}))
            local id=steps.create(h,"task",{level="private",owner={kind="user",id=member_id}})
            local request=operations.move_request(target,id,"source-authority")
            local plan,plan_err=call("plan_move",request); assert(plan, "plan: "..steps.detail(plan_err));test.is_true(plan.allowed)
            steps.one(h,{op="set",item=id,values={owner={kind="user",id=admin.id}}})
            local _,err=call("direct",{target="app:hardening_probe",input={op="move",owner={board_id=h.id,operation_id=uuid.v4(),
                status="pending",processed=0,counts={},data={plan=plan,request={board_id=h.id,item=id,to_board=target.id,map={}}}}}})
            test.eq(assert(target.call("count",{})).total,0)
            test.not_nil(err);test.eq(err:kind(),errors.PERMISSION_DENIED)
        end)

        test.it("rechecks copied field access after group membership is revoked", function()
            local d=declaration()
            d.fields[1].access={read={{group="app.security:work_admin"}}}
            local h=scoped.board(scoped.admin(),d)
            local target=scoped.board(scoped.admin(),declaration())
            local call,member_id=fixture.user(h, "admin", "app:hardening_probe_call")
            assert(h.call("grant",{subject_id=member_id,mask=7}))
            assert(target.call("grant",{subject_id=member_id,mask=3}))
            local id=steps.create(h,"task",{title="copied secret"})
            local request=operations.move_request(target,id,"field-authority")
            local plan=assert(call("plan_move",request));test.is_true(plan.allowed)
            actors.set_groups(member_id, { actors.MEMBERS })
            test.not_nil(assert(call("get",{item={id=id}})).item)
            local _,err=call("direct",{target="app:hardening_probe",input={op="move",owner={board_id=h.id,operation_id=uuid.v4(),
                status="pending",processed=0,counts={},data={plan=plan,request={board_id=h.id,item=id,to_board=target.id,map={}}}}}})
            test.eq(assert(target.call("count",{})).total,0)
            test.not_nil(err);test.eq(err:kind(),errors.PERMISSION_DENIED)
        end)
    end)
end

return { run = test.run_cases(define) }
