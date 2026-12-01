-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
local json=require("json")
local job_wait = require("job_wait")
local function define()
    test.describe("model release retention and cleanup",function()
        test.it("finishes a fresh model release whose children are already published",function()
            local h=fixture.catalog();fixture.boot(h)
            local p=assert(h.call("get",{product={sku="RDG-moss-40"}})).product
            assert(h.call("release",{items={{product={id=p.product_id},expect_version=p.version,channels={"web"}}}}))
            for attempt=1,2 do
                local model=assert(h.call("get",{product={sku="RDG"}})).product
                local out=assert(h.call("release",{items={{product={id=model.product_id},expect_version=model.version,channels={"web"}}},idempotency={namespace="fresh",key=tostring(attempt)}}))
                local queued = out.outcomes[1]
                test.eq(job_wait.settled(queued.job_id, 30).status, "done")
                test.eq(assert(h.call("get_model_release",{request_id=queued.request_id})).status,"done")
            end
        end)
        test.it("uses predicate-leading schema cleanup indexes without sorting",function()
            local h=fixture.catalog();local db=assert(database.open());local catalog=assert(database.catalog(db,h.id))
            local set_table = catalog.item_table .. "_set"
            if db:type()=="sqlite" then
                local cases={
                    {"SELECT product_id,attribute_id,ctx,path FROM kickside_pim_ref WHERE catalog_id=$1 AND attribute_id=$2 ORDER BY product_id,attribute_id,ctx,path LIMIT 50",{h.id,1},"catalog_id=? AND attribute_id=?"},
                    {"SELECT col,value_key,product_id FROM "..set_table.." WHERE col=$1 ORDER BY col,value_key,product_id LIMIT 50",{"f1"},"col=?"}}
                for _,case in ipairs(cases) do
                    local plan=assert(db:query("EXPLAIN QUERY PLAN "..case[1],case[2]));local text=json.encode(plan)
                    test.is_nil(text:find("TEMP B-TREE",1,true),text);test.not_nil(text:find(case[3],1,true),text)
                end
            else
                local indexes=assert(db:query("SELECT indexdef FROM pg_indexes WHERE tablename IN ('kickside_pim_ref',$1)",{set_table}))
                local text=json.encode(indexes)
                test.not_nil(text:find("catalog_id, attribute_id, product_id, ctx, path",1,true),text)
                test.not_nil(text:find("col, value_key, product_id",1,true),text)
            end
            assert(db:release())
        end)
        test.it("compares unchanged releases with the requested channel's published snapshot",function()
            local h=fixture.catalog();fixture.boot(h)
            assert(h.call("apply_schema",{declaration={channels={{id="other",requirements={"web"}}}}}))
            local function publish(channel)
                local p=assert(h.call("get",{product={sku="RDG-moss-40"}})).product
                return assert(h.call("release",{items={{product={id=p.product_id},expect_version=p.version,channels={channel}}}}))
            end
            local first=publish("web")
            assert(h.call("apply",{items={{product={sku="RDG"},expect_version="any",set={{attr="core.care",value="B"}}}}}))
            publish("other")
            assert(h.call("apply",{items={{product={sku="RDG"},expect_version="any",set={{attr="core.care",value="Clean with a damp cloth."}}}}}))
            local again=publish("web")
            test.eq(again.outcomes[1].outcome,"unchanged");test.is_nil(again.seq)
            test.eq(again.outcomes[1].release_id,first.outcomes[1].release_id)
        end)
    end)
end
return {run=test.run_cases(define)}
