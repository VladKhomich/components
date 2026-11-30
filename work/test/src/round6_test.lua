-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local database = require("database")
local scoped = require("scoped")
local retention = require("retention")
local links = require("links")
local durations = require("durations")
local budget = require("budget")
local job_deadline = require("job_deadline")
local clock = require("clock")
local operations = require("operations")
local function define()
    test.describe("retention, board policy and operation limits", function()
        local setting_owner: fixture.Handle?
        test.after_each(function()
            if setting_owner then
                for _,key in ipairs({"comments_per_item","command_deadline_ms","read_deadline_ms","retention_batch","bulk_batch_items","bulk_batch_ops"}) do
                    assert(setting_owner.call("unset_setting",{namespace="kickside.work",key=key}))
                end
                setting_owner=nil
            end
        end)
        test.it("deletes incoming links in bounded complete-key pages without touching surviving targets", function()
            local admin = scoped.admin()
            local target, a, b = scoped.board(admin), scoped.board(admin), scoped.board(admin)
            local id = steps.create(target, "task")
            local survivor = steps.create(a, "task")
            local preserved = steps.create(b, "task")
            test.eq(steps.one(b, { op = "link", item = preserved, type = "relates",
                target = { board = a.id, item = survivor } }).status, "applied")
            for _, source in ipairs({ a, b }) do
                for first = 1, 205, 50 do
                    local creates: { steps.Map } = {}
                    for _ = first, math.min(first + 49, 205) do creates[#creates + 1] = { op = "create", type = "task" } end
                    local applied = assert(steps.apply(source, creates))
                    local batch: { steps.Map } = {}
                    for _, outcome in ipairs(applied.outcomes :: { steps.Map }) do
                        test.eq(outcome.status, "applied")
                        batch[#batch + 1] = { op = "link", item = outcome.item, type = "relates", target = { board = target.id, item = id } }
                    end
                    local linked = assert(steps.apply(source, batch))
                    for _, outcome in ipairs(linked.outcomes :: { steps.Map }) do test.eq(outcome.status, "applied") end
                end
            end

            local db = assert(database.open())
            local tx = assert(db:begin())
            for _ = 1, 4 do
                local page = assert(retention.delete_board(tx, db:type(), target.id, 100))
                test.eq(page.deleted, 100)
                test.is_true(page.needs_continue)
            end
            test.is_true(assert(links.exists(tx, b.id, preserved, "relates", a.id, survivor)))
            assert(tx:rollback())
            db:release()
            local deletion = steps.call(target, "delete", {})
            steps.deleted(target.id, nil, deletion.job_id :: string)
            local remaining = steps.call(b, "list_links", { item = { id = preserved } })
            test.eq(#remaining.links, 1)
        end)
        test.it("rejects unrepresentable retention windows in settings and declarations", function()
            local h=fixture.board()
            setting_owner=h
            for _,key in ipairs({"audit_days","trash_days","tombstone_days","interval_days"}) do
                for _,value in ipairs({106752,1152921504606846976}) do
                    local out,err=h.call("plan_schema",{declaration={policy={[key]=value}}})
                    test.is_nil(out,key);test.not_nil(err,key);test.eq(err:kind(),errors.INVALID,key)
                    test.eq(err:details().code,"invalid_policy",key)
                    local setting,serr=h.call("set_setting",{namespace="kickside.work",key=key,value=value})
                    test.is_true(serr~=nil or not setting or setting.success~=true,key)
                end
                test.not_nil(assert(h.call("plan_schema",{declaration={policy={[key]=106751}}})))
            end
        end)
        test.it("rejects ISO duration overflow before integer arithmetic", function()
            for _,raw in ipairs({"P106752D","P1152921504606846976D","PT9223372037S","PT999999999999999999999999999999999999H"}) do
                local seconds,err=durations.duration(raw)
                test.is_nil(seconds,raw);test.not_nil(err,raw);test.eq(err:kind(),errors.INVALID)
            end
            test.eq(assert(durations.duration("P106751D")),9223286400)
        end)
        test.it("rejects unknown WIP states including removal of a referenced state", function()
            local h=fixture.board({declaration=fixture.workflow(fixture.fresh_prefix())})
            setting_owner=h
            local out,err=h.call("plan_schema",{declaration={policy={wip={reveiw={limit=1,hard=true}}}}})
            test.is_nil(out);test.not_nil(err);test.eq(err:kind(),errors.INVALID);test.eq(err:details().code,"wip_state_unknown")
            assert(h.call("apply_schema",{declaration={policy={wip={review={limit=1,hard=true}}}}}))
            local d=fixture.workflow(h.prefix)
            for _,p in ipairs(d.processes) do
                local states={}
                for _,s in ipairs(p.states) do if s.id~="review" then states[#states+1]=s end end
                p.states=states
                local transitions={}
                for _,t in ipairs(p.transitions or {}) do if t.to~="review" then
                        if type(t.from)=="table" then
                            local from={}
                            for _,state in ipairs(t.from) do if state~="review" then from[#from+1]=state end end
                            t.from=from
                        end
                        transitions[#transitions+1]=t
                    end end
                p.transitions=transitions
            end
            local _,removed=h.call("plan_schema",{declaration={processes=d.processes}})
            test.not_nil(removed);test.eq(removed:kind(),errors.INVALID)
        end)
        test.it("uses the configured live comment admission and permits a board override", function()
            local h=fixture.board()
            setting_owner=h
            assert(h.call("set_setting",{namespace="kickside.work",key="comments_per_item",value=1}).success)
            local id=steps.create(h,"task")
            local first=steps.one(h,{op="comment",item=id,body="first"})
            local second=steps.one(h,{op="comment",item=id,body="second"})
            assert(h.call("unset_setting",{namespace="kickside.work",key="comments_per_item"}))
            test.eq(first.status,"applied");test.eq(second.status,"invalid");test.eq(second.findings[1].code,"comments_limit")
            assert(h.call("apply_schema",{declaration={policy={comments_per_item=2}}}))
            test.eq(steps.one(h,{op="comment",item=id,body="second"}).status,"applied")
        end)
        test.it("raises command and read deadlines through validated settings", function()
            local h=fixture.board()
            setting_owner=h
            for _,key in ipairs({"command_deadline_ms","read_deadline_ms"}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=10000}).success)
            end
            local before=clock.deadline(0, time.now()).ns
            local command=assert(job_deadline.bound(nil))
            local read=assert(budget.start(nil))
            for _,key in ipairs({"command_deadline_ms","read_deadline_ms"}) do assert(h.call("unset_setting",{namespace="kickside.work",key=key})) end
            test.is_true(command.ns-before>8000000000)
            test.is_true(read.deadline.ns-before>8000000000)
            local caller=clock.deadline(10, time.now())
            local short=assert(budget.start({deadline=caller.at}))
            test.eq(short.deadline.ns,caller.ns)
        end)
        test.it("uses configured retention pages and bulk item and apply chunks", function()
            local h=fixture.board()
            setting_owner=h
            operations.gate(h)
            for i=1,7 do steps.create(h,"task",{estimate=1}) end
            for key,value in pairs({retention_batch=205,bulk_batch_items=3,bulk_batch_ops=2}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}).success)
            end
            local db=assert(database.open())
            local boundary = steps.prune_events(db, h.id)
            test.is_true(boundary >= 1)
            local tx=assert(db:begin())
            for i=1,410 do
                assert(tx:execute([[INSERT INTO kickside_work_receipt (board_id,command_key,request_hash,principal,at,result,seq)
                    VALUES ($1,$2,'hash','fixture','2000-01-01T00:00:00.000000000Z','{}',1)]],{h.id,"limits-" .. i}))
            end
            steps.ensure_retention_position(tx)
            assert(tx:execute("UPDATE kickside_work_retention SET orphan_after='~',board_after=$1,inclusive=1,board_scan='all',board_through=NULL,discovery_turn=0 WHERE owner_id='work'",{h.id}))
            assert(tx:commit());db:release()
            local result=steps.retention_run()
            db=assert(database.open())
            local left=assert(fixture.count(db,"SELECT COUNT(*) AS n FROM kickside_work_receipt WHERE board_id=$1 AND command_key LIKE 'limits-%'",{h.id}))
            db:release()
            -- The shared budget includes eligible nonfixture receipts as well.
            test.is_true(left>=205 and left<410,"configured retention ceiling: " .. left)
            test.is_true(result.needs_continue)
            local started=assert(h.call("bulk",{key="tuned",query={},ops_template={{op="set",values={estimate=2}}}}))
            operations.gate(h,true)
            local done=operations.finished(h,started.bulk_id)
            test.eq(done.status,"done");test.eq(done.processed,7)
            local progress={}
            local chunks: { [string]: integer } = {}
            for _,event in ipairs(steps.events(h, boundary + 1)) do
                if event.type=="kickside.work.events:bulk.progress" then progress[#progress+1]=event.body.processed end
                local key = event.body.command_key
                local chunk = key and key:match("^(apply/bulk/[^/]+/%d+/%d+)/")
                local outcomes = event.body.receipt and event.body.receipt.result.outcomes
                if chunk and outcomes then chunks[chunk] = (chunks[chunk] or 0) + #outcomes end
            end
            test.eq(#progress,3);test.eq(progress[1],3);test.eq(progress[2],6);test.eq(progress[3],7)
            local total=0
            for _,count in pairs(chunks) do test.is_true(count<=2);total=total+count end
            test.eq(total,7)
            for _,key in ipairs({"retention_batch","bulk_batch_items","bulk_batch_ops"}) do assert(h.call("unset_setting",{namespace="kickside.work",key=key})) end
        end)
        test.it("refuses templates larger than the configured bulk apply chunk", function()
            local h=fixture.board()
            setting_owner=h
            assert(h.call("set_setting",{namespace="kickside.work",key="bulk_batch_ops",value=1}).success)
            local out,err=h.call("bulk",{key="large-template",query={},ops_template={
                {op="set",values={estimate=2}},{op="set",values={title="updated"}}}})
            test.is_nil(out);test.not_nil(err);test.eq(err:kind(),errors.INVALID);test.eq(err:details().code,"bulk_template_limit")
        end)
        test.it("validates operational controls and their safe ceilings", function()
            local h=fixture.board()
            setting_owner=h
            local bounds={comments_per_item={1,100000},command_deadline_ms={1,60000},read_deadline_ms={1,60000},
                retention_batch={205,5000},bulk_batch_items={1,2000},bulk_batch_ops={1,200}}
            for key,range in pairs(bounds) do
                for _,value in ipairs({range[1]-1,range[2]+1,1.5}) do
                    local out,err=h.call("set_setting",{namespace="kickside.work",key=key,value=value})
                    test.is_true(err~=nil or not out or out.success~=true,key)
                end
                for _,value in ipairs(range) do
                    local out,err=h.call("set_setting",{namespace="kickside.work",key=key,value=value})
                    test.is_nil(err,steps.detail(err));test.is_true(out.success,key)
                end
                assert(h.call("unset_setting",{namespace="kickside.work",key=key}))
            end
        end)
    end)
end
return {run=test.run_cases(define)}
