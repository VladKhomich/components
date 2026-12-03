-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local scoped = require("scoped")
local funcs = require("funcs")
local jobs = require("jobs")
local fixture=require("fixture")
local steps=require("steps")
local sql = require("sql")
local operations=require("operations")
local gates=require("gates")
local durations=require("durations")
local limits=require("limits")
local function define()
    test.describe("projection and pack budgets",function()
        local held: fixture.Handle?
        test.after_each(function()
            if held then
                for key in pairs(limits.KEYS) do assert(held.call("unset_setting",{namespace="kickside.work",key=key})) end
                held=nil
            end
        end)
        test.it("rejects positive subnanosecond durations even with signed and zero options",function()
            for _,raw in ipairs({"PT0.0000000001S","PT0.0000000009S","PT0." .. string.rep("0",400) .. "1S"}) do
                for _,options in ipairs({{}, {zero=true}, {signed=true}}) do
                    local value,err=durations.duration(raw,options)
                    test.is_nil(value,raw);test.not_nil(err);test.eq(err:kind(),errors.INVALID)
                end
            end
            local negative,err=durations.duration("-PT0.0000000001S",{signed=true,zero=true})
            test.is_nil(negative);test.eq(err:kind(),errors.INVALID)
            test.eq(assert(durations.duration("PT0S",{zero=true})),0)
            test.eq(assert(durations.after("2026-01-01T00:00:00.000000000Z","PT0.000000001S")),"2026-01-01T00:00:00.000000001Z")
        end)
        test.it("reads a page gate released before the worker starts listening", function()
            local h = fixture.board()
            operations.page_gate(h, false)
            operations.release(h, "work_bulk_page_gate")
            local released, err = gates.wait_for_release(h.id, "work_bulk_page_gate")
            test.is_true(released, steps.detail(err))
        end)
        test.it("replays an accepted bulk chunk after both batching settings change",function()
            local h=fixture.board();held=h
            operations.gate(h)
            for _=1,5 do steps.create(h,"task",{estimate=1}) end
            for key,value in pairs({bulk_batch_items=4,bulk_batch_ops=2}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}).success)
            end
            operations.page_gate(h,false)
            local db=assert(sql.get("app:db"))
            assert(db:execute("UPDATE work_bulk_page_gate SET interrupt=2 WHERE board_id=$1",{h.id}));db:release()
            local started=assert(h.call("bulk",{key="settings-replay",query={},ops_template={{op="set",values={estimate=2}}}}))
            operations.gate(h,true)
            steps.wait_for("first accepted chunk",function(): boolean
                local db=assert(sql.get("app:db"))
                local gate=assert(db:query("SELECT arrived FROM work_bulk_page_gate WHERE board_id=$1",{h.id}))[1]
                db:release();return tonumber(gate.arrived)==1
            end)
            for key,value in pairs({bulk_batch_items=1,bulk_batch_ops=1}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}).success)
            end
            operations.release(h, "work_bulk_page_gate")
            local done=operations.finished(h,started.bulk_id)
            test.eq(done.status,"done");test.eq(done.processed,5);test.eq(done.applied,5)
            local items=assert(h.call("query",{})).items
            for _,item in ipairs(items) do test.eq(item.version,2);test.eq(item.values.estimate,2) end
        end)
        test.it("executes rebuild and follow migration in configured one-item batches",function()
            local h=fixture.board();held=h
            for key,value in pairs({rebuild_batch=1,rebuild_batches_per_run=1,migration_batch=1,migration_batches_per_run=1}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}).success)
            end
            for _=1,5 do steps.create(h,"task",{estimate=1}) end
            assert(h.call("apply_schema",{declaration={
                fields={{code="child_count",type="rollup",form="int",of="children",fn="count"}},
                item_types={{id="task",process="delivery",fields={"title","estimate","child_count"}}}
            }}))
            local facts = steps.recompute_facts(h, 5)
            local ranges=0
            local db=assert(sql.get("app:db"))
            for _,event in ipairs(facts) do
                local span=event.body.recompute
                test.eq(assert(fixture.count(db,"SELECT COUNT(*) AS n FROM kickside_work_item WHERE board_id=$1 AND item_id>$2 AND item_id<=$3",{h.id,span.after,span.through})),1)
                ranges=ranges+1
            end
            db:release();test.eq(ranges,5)
            assert(h.call("apply_schema",{declaration={processes={{id="delivery",initial="backlog",migration="follow",map={open="backlog"},states={{id="backlog",category="started"}}}}}}))
            steps.wait_for("five migrated items",function(): boolean
                return assert(h.call("count",{where={field="state",op="eq",value="backlog"}})).total==5
            end)
            local times: {[string]:integer}={}
            for _,event in ipairs(steps.events(h)) do
                if event.type=="kickside.work.events:item.migrated" then times[event.body.at]=(times[event.body.at] or 0)+1 end
            end
            local count=0
            for _,n in pairs(times) do test.eq(n,1);count=count+n end
            test.eq(count,5)
        end)
        test.it("limits pack effects per run with committed settings", function()
            local admin = scoped.admin()
            local h = scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, "app.pack_catalog:kanban_pack")
            held = h
            for _, key in ipairs({ "pack_steps_per_run", "operation_batches_per_run" }) do
                test.is_true(steps.call(h, "set_setting", { namespace = "kickside.work", key = key, value = 1 }).success)
            end
            local request = { pack = "app.pack_catalog:kanban_next_pack", key = "one-step", expected_generation = 1 }
            local started = steps.call(h, "pack_apply", request)
            test.is_true(({ pending = true, running = true, done = true })[started.status] == true)
            local job_id = started.job_id :: string
            steps.wait_for_slot(job_id)
            test.is_true(assert(jobs.get_job(job_id)).execution_seq >= 2)
            local replay = steps.call(h, "pack_apply", request)
            test.eq(replay.status, "done")
            test.eq(replay.operation_id, started.operation_id)
            test.eq(steps.call(h, "get_schema", {}).pack.version, "2.0.0")
        end)
        test.it("validates install throughput controls and preserves defaults",function()
            local h=fixture.board();held=h
            local bounds={storage_batch={100,1,1000},plugin_projection_batch={20,1,100},plugin_discovery_batch={200,1,200},projection_catchup_ticks={1000,1,100000},cleanup_batch={100,1,5000},plugin_batch={20,1,100},plugin_batches_per_run={1,1,100},rebuild_batch={500,1,500},rebuild_batches_per_run={20,1,100},migration_batch={500,1,500},migration_batches_per_run={20,1,100},rebalance_batch={500,1,500},rebalance_batches_per_run={20,1,100},pack_steps_per_run={20,1,100},operation_batches_per_run={20,1,100}}
            for key,rule in pairs(bounds) do
                for _,value in ipairs({rule[2]-1,rule[3]+1,1.5}) do
                    local out,err=h.call("set_setting",{namespace="kickside.work",key=key,value=value})
                    test.is_true(err~=nil or not out or not out.success,key)
                end
                for _,value in ipairs({rule[2],rule[3]}) do
                    local out=assert(h.call("set_setting",{namespace="kickside.work",key=key,value=value}))
                    test.is_true(out.success,key);test.eq(assert(limits.read())[key],value)
                end
                assert(h.call("unset_setting",{namespace="kickside.work",key=key}))
                test.eq(assert(limits.read())[key],rule[1],key)
            end
        end)
    end)
end

local function setting_definition()
    test.describe("operational setting definitions", function()
        test.it("uses the integer bounds supplied by Settings", function()
            local definition = { schema = { type = "integer", minimum = 2, maximum = 1500 } }
            local accepted, accept_err = funcs.call("kickside.work.settings:validate", {
                key = "storage_batch", value = 1001, definition = definition,
            })
            local rejected, reject_err = funcs.call("kickside.work.settings:validate", {
                key = "storage_batch", value = 1, definition = definition,
            })
            test.is_nil(accept_err)
            test.is_true((assert(accepted) :: { valid: boolean }).valid)
            test.is_nil(rejected)
            test.eq(assert(reject_err):kind(), errors.INVALID)
            test.eq(reject_err:details().code, "invalid_setting")
        end)
    end)
end

return { run = test.run_cases(define), setting_definition = test.run_cases(setting_definition) }
