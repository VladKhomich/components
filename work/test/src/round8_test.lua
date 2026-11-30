-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local item_repo = require("item_repo")
local test=require("test")
local fixture=require("fixture")
local steps=require("steps")
local database = require("database")
local limits=require("limits")
local threads=require("threads")
local retention_repo = require("retention_repo")
local policy = require("policy")
local time=require("time")
local sql=require("sql")
local clock=require("clock")
local lifecycle_command = require("lifecycle_command")
local probe=require("probe")
local function define()
    test.describe("retired items, protected reads and projection budgets",function()
        local held: fixture.Handle?
        test.after_each(function()
            if held then
                for key in pairs(limits.DEFINITIONS) do assert(held.call("unset_setting",{namespace="kickside.work",key=key})) end
                held=nil
            end
        end)
        test.it("migrates past a retained retired tombstone and rebuild skips purged identities",function()
            local h=fixture.board();held=h
            for key,value in pairs({rebuild_batch=1,rebuild_batches_per_run=1,migration_batch=1,migration_batches_per_run=1}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}).success)
            end
            local ids: {string}={}
            for _=1,6 do ids[#ids+1]=steps.create(h,"task",{estimate=1}) end
            table.sort(ids)
            steps.one(h,{op="delete",item=ids[1]})
            assert(steps.trusted_append(h, {thread_id=h.id,events={{type="kickside.work.events:item.purged",subject="i:" .. ids[1],body={item=ids[1],actor="system:kickside.work.retention",at=clock.timestamp(time.now()),source="retention"}}}}))
            assert(h.call("settle",{}))
            test.is_nil(threads.retire(h.id,{"i:" .. ids[1]}))
            assert(h.call("apply_schema",{declaration={
                fields={{code="child_count",type="rollup",form="int",of="children",fn="count"}},
                item_types={{id="task",process="delivery",fields={"title","estimate","child_count"}}}
            }}))
            local facts = steps.recompute_facts(h, 5)
            local ranges=0
            local db=assert(database.open())
            for _,event in ipairs(facts) do
                local span=event.body.recompute
                test.eq(assert(fixture.count(db,"SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id=$1 AND life<>'purged' AND item_id>$2 AND item_id<=$3",{h.id,span.after,span.through})),1)
                ranges=ranges+1
            end
            db:release();test.eq(ranges,5)
            assert(h.call("apply_schema",{declaration={processes={{id="delivery",initial="backlog",migration="follow",map={open="backlog"},states={{id="backlog",category="started"}}}}}}))
            steps.wait_for("five migrated items",function(): boolean
                local db=assert(database.open())
                local n=assert(fixture.count(db,"SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id=$1 AND state='backlog'",{h.id}))
                db:release();return n==5
            end)
            local times: {[string]:integer}={}
            for _,event in ipairs(steps.events(h)) do
                if event.type=="kickside.work.events:item.migrated" then times[event.body.at]=(times[event.body.at] or 0)+1 end
            end
            local count=0
            for _,n in pairs(times) do test.eq(n,1);count=count+n end
            test.eq(count,5)
        end)

        test.it("settles advance and timer admission after permanent retirement",function()
            local h=fixture.board({ policy = "app:worker_fixture_calls" })
            local id=steps.create(h,"task")
            steps.one(h,{op="delete",item=id})
            assert(steps.trusted_append(h, {thread_id=h.id,events={{type="kickside.work.events:item.purged",subject="i:" .. id,body={item=id,actor="system:kickside.work.retention",at=clock.timestamp(time.now()),source="retention"}}}}))
            assert(h.call("settle",{}))
            test.is_nil(threads.retire(h.id,{"i:" .. id}))
            local before=#steps.events(h)
            for _,worker in ipairs({"advance","process"}) do
                local result,err=h.call("worker_batch",{worker=worker,item=id,state="open",visit=1,timer="stale"})
                test.is_nil(err,tostring(err));test.not_nil(result)
                test.eq(result.record.status,"completed")
            end
            test.eq(#steps.events(h),before)
        end)
        test.it("bounds protected approval and generation inspection and continues",function()
            local h = fixture.board({ bare = true })
            local declaration = fixture.declaration(h.prefix)
            declaration.processes = { { id = "delivery", initial = "open", migration = "pin", states = {
                { id = "open", category = "started", kind = "gate", release_when = {
                    approvals = { min = 1, from = { { kind = "user", id = h.actor:id() } } },
                } },
            } } }
            steps.call(h, "apply_schema", { declaration = declaration })
            local creates: { steps.Map } = {}
            for i = 1, 12 do creates[i] = { op = "create", type = "task" } end
            for _, item in ipairs(steps.apply_batches(h, creates)) do
                local approved = steps.call(h, "approve", { item = item.item, visit = 1 })
                test.eq(approved.outcomes[1].status, "applied")
            end
            for i = 1, 12 do
                steps.call(h, "apply_schema", { declaration = { fields = {
                    { code = "title", form = "text", track = true, title = "Title " .. i },
                } } })
            end
            local now = clock.deadline(0, time.now():add(366 * 24 * time.HOUR))
            local db = assert(database.open())
            local cutoff = steps.retention_visit(db, h.id, policy.DEFAULTS, now).cutoffs
            local tx = assert(db:begin())
            local cursor: string? = nil
            local generations, approvals, exhausted = false, false, false
            for _ = 1, 80 do
                local page = assert(retention_repo.prune_page(tx, db:type(), h.id, 8, cursor, cutoff, 0))
                test.is_true((page.spent or page.removed) <= 8)
                if not page.more then
                    exhausted = true
                    break
                end
                local next_cursor = assert(page.cursor)
                test.is_true(next_cursor ~= cursor)
                if next_cursor:find("kickside_work_generation", 1, true) then
                    test.is_true((page.examined or 0) > 0)
                    generations = true
                elseif next_cursor:find("kickside_work_approval", 1, true) then
                    test.is_true((page.examined or 0) > 0)
                    approvals = true
                end
                cursor = next_cursor
            end
            test.is_true(exhausted)
            test.is_true(generations)
            test.is_true(approvals)
            test.eq(assert(fixture.count(tx, "SELECT COUNT(*) AS n FROM kickside_work_generation WHERE board_id=$1", { h.id })), 13)
            test.eq(assert(fixture.count(tx, "SELECT COUNT(*) AS n FROM kickside_work_approval WHERE board_id=$1", { h.id })), 12)
            assert(tx:rollback())
            db:release()
        end)
        test.it("sets PostgreSQL timeout from the remaining deadline",function()
            local statements: {string}={}
            local tx={execute=function(_self: unknown,statement: string,_params: {unknown}): (unknown,error?)
                statements[#statements+1]=statement;return {},nil
            end}
            local until_at=clock.deadline(10000, time.now())
            test.is_nil(database.read_snapshot(tx :: any, until_at, sql.type.POSTGRES))
            local milliseconds=statements[2]:match("(%d+)ms")
            test.not_nil(milliseconds,"statement timeout consumes the effective allowance")
            local timeout=tonumber(milliseconds)
            test.not_nil(timeout);test.is_true(timeout>9000 and timeout<=10000)
            statements={}
            test.is_nil(database.read_snapshot(tx :: any, clock.deadline(25, time.now()), sql.type.POSTGRES))
            timeout=tonumber(statements[2]:match("(%d+)ms"))
            test.is_true(timeout>=1 and timeout<=25)
            local err=database.read_snapshot(tx :: any, clock.deadline(-1, time.now()), sql.type.POSTGRES)
            test.not_nil(err);test.eq(err:kind(),errors.TIMEOUT)
        end)
        test.it("runs a three second PostgreSQL read with a raised setting and honors a shorter caller deadline",function()
            local db=assert(database.open());local dialect=db:type();db:release()
            if dialect~="postgres" then return end
            local h = fixture.board({ policy = "app:read_budget_fixture_calls" }); held = h
            assert(h.call("set_setting",{namespace="kickside.work",key="read_deadline_ms",value=10000}).success)
            local result,err=h.executor:call("app:round8_read_budget",{board_id=h.id,seconds=3})
            test.is_nil(err,tostring(err));test.not_nil(result)
            result,err=h.executor:call("app:round8_read_budget",{board_id=h.id,seconds=0.3,budget={deadline=clock.deadline(100, time.now()).at}})
            test.is_nil(result);test.not_nil(err)
        end)
        test.it("bounds internal storage chunks with committed settings",function()
            local h=fixture.board();held=h
            assert(h.call("set_setting",{namespace="kickside.work",key="storage_batch",value=1}).success)
            local calls=0
            local db={query=function(_self: unknown,_statement: string,params: {unknown})
                calls=calls+1
                test.is_true(#params<=2,"one board binding and one item per statement")
                return {},nil
            end}
            local items,err=item_repo.many(db :: any,h.id,{"a","b","c"},assert(limits.read()).storage_batch)
            test.is_nil(err,tostring(err));test.eq(#items,0);test.eq(calls,3)
        end)
        test.it("uses settings for projection registration discovery and removal pages",function()
            local h=fixture.board();held=h
            for key in pairs({plugin_batch=true,plugin_batches_per_run=true,plugin_projection_batch=true,plugin_discovery_batch=true}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=1}).success)
            end
            local settings = assert(limits.read())
            probe.reset(false)
            local complete, err = lifecycle_command.converge("fixture", probe.row(), settings)
            test.is_nil(err, steps.detail(err))
            test.is_false(complete)
            test.eq(probe.counts().registered, 1)
            test.eq(probe.counts().limit, 1)
            probe.reset(true)
            complete, err = lifecycle_command.converge("fixture", probe.row(), settings)
            test.is_nil(err, steps.detail(err))
            test.is_false(complete)
            test.eq(probe.counts().removed, 1)
            test.eq(probe.counts().limit, 1)
        end)
    end)
end
return {run=test.run_cases(define)}
