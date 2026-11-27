-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local values = require("values")
local clock = require("clock")
local types = require("types")
local database = require("database")

local component = require("component")
local funcs = require("funcs")
local registry = require("registry")
local json=require("json")

local function define()
    test.describe("audit regressions", function()
        test.it("continues when retiring an expired child makes its parent collectable",function()
            local h=fixture.catalog()
            assert(h.call("apply_schema",{declaration={policy={audit_days=1}}}))
            local out=assert(h.call("apply",{items={
                {term={vocabulary="categories",code="a-old-parent"},labels={en="Parent"}},
                {term={vocabulary="categories",code="z-old-child"},labels={en="Child"},parent="a-old-parent"},
                {term={vocabulary="categories",code="z-old-child"},retired=true},
                {term={vocabulary="categories",code="a-old-parent"},retired=true}
            }}))
            test.is_true(out.applied,json.encode(out))
            local db=assert(database.open())
            assert(db:execute("UPDATE kickside_pim_term SET retired_at='2000-01-01T00:00:00Z' WHERE catalog_id=$1 AND retired=1",{h.id}))
            assert(db:release())
            assert(fixture.retain())
            local read=assert(database.open())
            local rows=assert(read:query("SELECT code FROM kickside_pim_term WHERE catalog_id=$1 AND retired=1",{h.id}))
            assert(read:release())
            test.eq(#rows,0,"removing a protection must schedule its newly eligible dependent")
        end)
        test.it("ages unreferenced storage while preserving current publications and generations",function()
            local h=fixture.catalog()
            fixture.boot(h)
            assert(h.call("apply_schema",{declaration={channels={{id="other",requirements={"web"}}}}}))
            local function release(channel:string): string
                local p=assert(h.call("get",{product={sku="RDG-moss-40"}})).product
                local result=assert(h.call("release",{items={{product={id=p.product_id},expect_version=p.version,channels={channel}}}})).outcomes[1]
                assert(result.release_id,json.encode(result))
                return result.release_id
            end
            local first=release("web")
            assert(h.call("apply",{items={{product={sku="RDG"},expect_version="any",set={{attr="core.care",value="second"}}}}}))
            local protected=release("other")
            assert(h.call("apply",{items={{product={sku="RDG"},expect_version="any",set={{attr="core.care",value="third"}}}}}))
            local current=release("web")
            assert(h.call("apply_schema",{declaration={policy={audit_days=1}}}))
            local db=assert(database.open())
            assert(db:execute("UPDATE kickside_pim_release SET created_at='2000-01-01T00:00:00Z' WHERE catalog_id=$1",{h.id}))
            for n=1,510 do
                assert(db:execute([[WITH source AS (SELECT * FROM kickside_pim_release WHERE catalog_id=$1 AND release_id=$2) INSERT INTO kickside_pim_release(catalog_id,release_id,product_id,version,generation,snapshot,hash,channels,seq,created_at)
                    SELECT catalog_id,$3,product_id,version,generation,snapshot,hash,channels,seq,created_at FROM source]],{h.id,first,"old-"..n}))
            end
            -- More protected releases than a catalog's full page must not
            -- hide the superseded releases following them in the age keyset.
            for n=1,60 do
                local kept="0-protected-"..n
                assert(db:execute([[WITH source AS (SELECT * FROM kickside_pim_release WHERE catalog_id=$1 AND release_id=$2)
                    INSERT INTO kickside_pim_release(catalog_id,release_id,product_id,version,generation,snapshot,hash,channels,seq,created_at)
                    SELECT catalog_id,$3,product_id,version,generation,snapshot,hash,channels,seq,created_at FROM source]],{h.id,first,kept}))
                assert(db:execute([[WITH source AS (SELECT * FROM kickside_pim_release WHERE catalog_id=$1 AND release_id=$2)
                    INSERT INTO kickside_pim_publication(catalog_id,channel,product_id,release_id,state,seq,updated_at)
                    SELECT catalog_id,$3,product_id,release_id,'published',seq,created_at FROM source]],{h.id,kept,"protected-"..n}))
            end
            assert(db:execute([[INSERT INTO kickside_pim_publication(catalog_id,channel,product_id,release_id,state,seq,updated_at)
                VALUES($1,'web','old-product',$2,'withdrawn',1,'2000-01-01T00:00:00Z')]],{h.id,first}))
            assert(db:execute([[INSERT INTO kickside_pim_generation(catalog_id,generation,declaration,compiled,digest,class,actor,applied_seq,applied_at)
                SELECT catalog_id,999,declaration,compiled,digest,class,actor,applied_seq,'2000-01-01T00:00:00Z' FROM kickside_pim_generation WHERE catalog_id=$1 AND generation=1]],{h.id}))
            assert(db:execute("UPDATE kickside_pim_generation SET applied_at='2000-01-01T00:00:00Z' WHERE catalog_id=$1",{h.id}))
            assert(db:execute("INSERT INTO kickside_pim_attribute_usage(catalog_id,attribute_id,products) VALUES($1,999,0)",{h.id}))
            assert(h.call("apply",{items={{term={vocabulary="categories",code="old-retired"},labels={en="Old"},retired=true}}}))
            -- Age through the owned term timestamp once that column exists.
            local columns=assert(db:query("SELECT * FROM kickside_pim_term WHERE catalog_id=$1 AND code='old-retired'",{h.id}))
            if columns[1].retired_at~=nil then assert(db:execute("UPDATE kickside_pim_term SET retired_at='2000-01-01T00:00:00Z' WHERE catalog_id=$1 AND code='old-retired'",{h.id})) end
            assert(db:execute("UPDATE kickside_pim_retention SET catalog_id='',inclusive=0,product_after='',deadline_ms=NULL WHERE owner_id='pim'",{}))
            for _=1,100 do
                local out=assert(funcs.call("kickside.pim.jobs:owner",{}))
                test.is_true(out.success,tostring(out.error));test.is_true(out.deleted<=500)
                if not out.needs_continue then break end
            end
            local releases=assert(db:query("SELECT release_id FROM kickside_pim_release WHERE catalog_id=$1 ORDER BY release_id",{h.id}))
            local generations=assert(db:query("SELECT generation FROM kickside_pim_generation WHERE catalog_id=$1 AND generation=999",{h.id}))
            local usage=assert(db:query("SELECT * FROM kickside_pim_attribute_usage WHERE catalog_id=$1 AND attribute_id=999",{h.id}))
            local terms=assert(db:query("SELECT * FROM kickside_pim_term WHERE catalog_id=$1 AND code='old-retired'",{h.id}))
            local tombs=assert(db:query("SELECT * FROM kickside_pim_publication WHERE catalog_id=$1 AND state<>'published'",{h.id}))
            assert(db:release())
            test.eq(#releases,62)
            local kept={};for _,r in ipairs(releases) do kept[r.release_id]=true end
            test.is_true(kept[protected]);test.is_true(kept[current])
            test.eq(#generations,0);test.eq(#usage,0);test.eq(#terms,0);test.eq(#tombs,0)
        end)
        test.it("uses a catalog leading creation cleanup index",function()
            local h=fixture.catalog()
            local db=assert(database.open())
            if db:type()~="sqlite" then db:release();return end
            local plans=""
            for _,row in ipairs(assert(db:query("EXPLAIN QUERY PLAN SELECT component_id FROM kickside_pim_creation WHERE catalog_id=$1 ORDER BY component_id LIMIT 50",{h.id}))) do plans=plans..row.detail end
            assert(db:release())
            test.not_nil(plans:find("SEARCH",1,true),plans)
            test.is_nil(plans:find("TEMP B-TREE",1,true),plans)
        end)
        test.it("advances healthy cleanup past a blocked cleanup component",function()
            local bad=fixture.catalog()
            local healthy=fixture.catalog()
            local db=assert(database.open())
            local kept=assert(db:query("SELECT compiled FROM kickside_pim_catalog WHERE catalog_id=$1",{bad.id}))[1].compiled
            assert(db:execute("UPDATE kickside_pim_catalog SET compiled='broken' WHERE catalog_id=$1",{bad.id}))
            assert(db:execute("INSERT INTO kickside_pim_cleanup(catalog_id,cleaned,attempted_at) VALUES($1,0,''),($2,0,'1')",{bad.id,healthy.id}))
            assert(db:release())
            local out,err=funcs.call("kickside.pim.jobs:owner",{})
            local read=assert(database.open())
            local remains=database.catalog(read,healthy.id)
            assert(read:execute("UPDATE kickside_pim_catalog SET compiled=$1 WHERE catalog_id=$2",{kept,bad.id}))
            assert(read:execute("DELETE FROM kickside_pim_cleanup WHERE catalog_id IN ($1,$2)",{bad.id,healthy.id}))
            assert(read:release())
            test.is_nil(err,tostring(err))
            test.is_true(out.success)
            test.eq(out.blocked[1].component_id,bad.id)
            test.is_nil(remains)
        end)
        test.it("accepts the default schema supplied by the Agents tool catalog", function()
            local h = fixture.catalog({ bare = true })
            local choices = assert(h.call("schema_options", {})).plugins
            local plugin
            for _, item in ipairs(choices) do
                if item.plugin == "app:incomplete_tool_plugin" then plugin = item end
            end
            test.not_nil(plugin)
            test.eq(plugin.tools[1], "app:incomplete_tool")
        end)
        test.it("reports blocked catalogs while preserving healthy retention continuation",function()
            local h=fixture.catalog()
            local db=assert(database.open())
            local current=assert(database.catalog(db,h.id))
            for n=1,12 do
                assert(db:execute([[INSERT INTO kickside_pim_catalog(catalog_id,generation,compiled,digest,layout_digest,item_table,applied_seq,product_count,item_count,trashed_count,tombstone_floor_seq,created_at,updated_at)
                    VALUES($1,1,$2,'d','d',$3,0,0,0,0,0,'2000','2000')]],{string.format("zz-audit-blocked-%02d",n),n==1 and "broken" or json.encode(current.compiled),current.item_table}))
            end
            assert(database.set_retention_position(db,{catalog_id="zz-audit-blocked-",inclusive=0,product_after=""}))
            assert(db:release())
            local out,err=funcs.call("kickside.pim.jobs:owner",{})
            local clean=assert(database.open())
            assert(clean:execute("DELETE FROM kickside_pim_catalog WHERE catalog_id LIKE 'zz-audit-blocked-%'",{}))
            assert(clean:execute("UPDATE kickside_pim_retention SET catalog_id='',inclusive=0,product_after=''",{}))
            assert(clean:release())
            test.is_nil(err,tostring(err))
            test.is_true(out.success,tostring(out.error))
            test.is_true(out.needs_continue)
            test.eq(out.blocked[1].component_id,"zz-audit-blocked-01")
            test.eq(out.blocked[1].error:details().code,"row_corrupt")
        end)
        test.it("prunes expired receipts proposals and completed release work in bounded pages",function()
            local h=fixture.catalog()
            local db=assert(database.open())
            local tx=assert(db:begin())
            for n=1,510 do
                assert(tx:execute([[INSERT INTO kickside_pim_receipt(catalog_id,marker,request_hash,result,first_seq,event_count,noop,expires_at)
                    VALUES($1,$2,'hash','{}',1,1,1,'2000-01-01T00:00:00Z')]],{h.id,"old-"..n}))
                assert(tx:execute([[INSERT INTO kickside_pim_proposal(catalog_id,proposal_id,origin,items,base,generation,status,created_by,created_at) VALUES($1,$2,'{}','[]','{}',1,'rejected','reader','2000-01-01T00:00:00Z')]],{h.id,"old-"..n}))
                assert(tx:execute([[INSERT INTO kickside_pim_release_job(catalog_id,request_id,model_id, version,root,identity,job_id,after_product,done,completed_at) VALUES($1,$2,'model',1,1,'{}','job','',1,'2000-01-01T00:00:00Z')]],{h.id,"old-"..n}))
            end
            assert(tx:commit()); assert(db:release())
            local removed=0
            for _=1,200 do
                local out=assert(funcs.call("kickside.pim.jobs:owner",{}))
                test.is_true(out.success,tostring(out.error))
                test.is_true(out.deleted<=500)
                removed=removed+out.deleted
                if not out.needs_continue then break end
            end
            local read=assert(database.open())
            local left=assert(read:query("SELECT COUNT(*) AS n FROM kickside_pim_release_job WHERE catalog_id=$1",{h.id}))[1].n
            local proposals=assert(read:query("SELECT COUNT(*) AS n FROM kickside_pim_proposal WHERE catalog_id=$1",{h.id}))[1].n
            assert(read:release())
            test.eq(tonumber(left),0)
            test.eq(tonumber(proposals),0)
            test.is_true(removed>=1530)
        end)
        test.it("stores successful noops only as receipts for the event window",function()
            local h=fixture.catalog()
            test.eq(steps.one(h,{product={sku="QUIET"},create={},status="active"}).outcome,"created")
            local before=assert(h.call("get_schema",{})).as_of
            local result=assert(h.call("apply",{idempotency={namespace="quiet",key="one"},items={{product={sku="QUIET"},expect_version="any",status="active"}}}))
            test.eq(result.outcomes[1].outcome,"unchanged")
            test.eq(assert(h.call("get_schema",{})).as_of,before)
            local db=assert(database.open())
            local actor=h.actor:id()
            local row=assert(db:query("SELECT expires_at FROM kickside_pim_receipt WHERE catalog_id=$1 AND marker=$2",
                {h.id,"r:5:quiet3:one"..#actor..":"..actor}))[1]
            assert(db:release())
            test.not_nil(row)
            test.is_true(row.expires_at < require("clock").after(require("clock").now(),91))
        end)
        test.it("replays a successful noop after an intervening write", function()
            local h=fixture.catalog()
            test.eq(steps.one(h,{product={sku="NOOP"},create={},status="active"}).outcome,"created")
            local request={idempotency={namespace="delivery",key="noop"},items={{product={sku="NOOP"},expect_version="any",status="active"}}}
            local first=assert(h.call("apply",request))
            test.eq(first.outcomes[1].outcome,"unchanged")
            test.eq(steps.one(h,{product={sku="NOOP"},expect_version="any",status="draft"}).outcome,"updated")
            local replay=assert(h.call("apply",request))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].outcome,"unchanged")
            test.eq(assert(steps.get(h,"NOOP")).product.status,"draft")
        end)
        test.it("stores effectful receipts outside event retention", function()
            local h=fixture.catalog()
            assert(h.call("apply",{idempotency={namespace="audit",key="receipt"},items={{product={sku="RECEIPT"},create={}}}}))
            local db=assert(database.open())
            local actor=h.actor:id()
            local rows,err=db:query("SELECT request_hash, result, expires_at FROM kickside_pim_receipt WHERE catalog_id=$1 AND marker=$2",
                {h.id,"r:5:audit7:receipt"..#actor..":"..actor})
            assert(db:release())
            test.is_nil(err,tostring(err))
            test.eq(#rows,1)
            test.not_nil(rows[1].expires_at)
            test.is_true(rows[1].expires_at < require("clock").after(require("clock").now(),91))
        end)
        test.it("caps retained proposal count per catalog",function()
            local h=fixture.catalog()
            test.eq(steps.one(h,{product={sku="QUOTA"},create={}}).outcome,"created")
            local db=assert(database.open())
            local tx=assert(db:begin())
            for n=1,1000 do
                assert(tx:execute([[INSERT INTO kickside_pim_proposal(catalog_id,proposal_id,origin,items,base,generation,status,created_by,created_at)
                    VALUES($1,$2,'{}','[]','{}',1,'pending','reader','2099-01-01T00:00:00Z')]],{h.id,"quota-"..n}))
            end
            assert(tx:commit());assert(db:release())
            local out,err=h.call("propose",{items={{product={sku="QUOTA"},status="draft"}}})
            test.is_nil(out)
            test.eq(err:details().code,"proposal_limit")
        end)
        test.it("bounds proposal payloads before storage", function()
            local h=fixture.catalog()
            test.eq(steps.one(h,{product={sku="PROPOSE"},create={}}).outcome,"created")
            local out,err=h.call("propose",{items={{product={sku="PROPOSE"},status="active"}},provenance={evidence=string.rep("x",262144)}})
            test.is_nil(out)
            test.eq(err:details().code,"proposal_budget_exceeded")
        end)
        test.it("fences proposal insertion after catalog removal", function()
            local h=fixture.catalog()
            local db=assert(database.open())
            assert(db:execute("DELETE FROM kickside_pim_catalog WHERE catalog_id=$1",{h.id}))
            local _,err=db:execute([[INSERT INTO kickside_pim_proposal (catalog_id,proposal_id,origin,items,base,generation,status,created_by,created_at)
                VALUES ($1,'late','{}','[]','{}',1,'pending','reader','2000-01-01T00:00:00Z')]],{h.id})
            assert(db:release())
            test.not_nil(err)
        end)
        test.it("members cannot invoke lifecycle batches", function()
            local entry=assert(registry.get("kickside.pim.security:module_runtime"))
            local policy=entry.data.policy
            for _,resource in ipairs(policy.resources) do
                test.is_nil(resource:find("*",1,true),resource)
                test.is_false(resource=="kickside.pim.jobs:plugins_batch")
            end
        end)
        test.it("places the revision producer capability on the lifecycle batch", function()
            for _,id in ipairs({"plugin_context","plugin_feed"}) do
                local entry=assert(registry.get("kickside.pim.binding:"..id))
                local policies = entry.data.security.policies
                test.eq(#policies, 4)
                test.eq(policies[1], "kickside.pim.security:catalog_registry")
                test.eq(policies[2], "kickside.pim.security:plugin_calls")
                test.eq(policies[3], "kickside.pim.security:plugin_description_cache")
                test.eq(policies[4], "kickside.pim.security:tools_catalog")
            end
            local entry=assert(registry.get("kickside.pim.jobs:plugins_batch"))
            test.eq(entry.data.security.policies[5], "kickside.pim.security:lifecycle_output_publish")
        end)
        test.it("checks quantity range after canonical conversion and rounding", function()
            local cfg: types.AttributeConfig = {units={kg="1",g="0.001"},canonical="kg",scale=2,range={0,10}}
            local shape: types.ValueShape = {form="quantity",cardinality="one",config=cfg}
            for _, raw in ipairs({"100 kg", "10010 g", "-1 kg"}) do
                local q = assert(values.normalize(shape, raw))
                local ordered, err = values.order("quantity", values.scalar(q), cfg)
                test.is_nil(ordered, raw)
                test.not_nil(err, raw)
            end
            test.eq(values.order("quantity", values.scalar(assert(values.normalize(shape, "10000 g"))), cfg), 1000)
        end)
        test.it("queries numeric collection members by equality keys", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", {declaration={aspects={{namespace="core",attributes={{code="numbers",type="kickside.pim.types:number",cardinality="set",index="number",config={scale=2}}}}}}}))
            test.eq(steps.one(h,{product={sku="NUMBERS"},create={},set={{attr="core.numbers",value={"1.5","2"}}}}).outcome,"created")
            for _, filter in ipairs({{op="has",value="1.5"},{op="in",value={"1.5"}}}) do
                local out = assert(h.call("query", {where={field="core.numbers",op=filter.op,value=filter.value}}))
                test.eq(#out.items,1)
            end
            test.eq(#assert(h.call("query", {where={field="core.numbers",op="nin",value={"1.5"}}})).items,0)
        end)
        test.it("filters publications on any channel", function()
            local h = fixture.catalog()
            fixture.boot(h)
            assert(h.call("release", {items={{product={sku="RDG-moss-40"},expect_version=steps.version(h,"RDG-moss-40"),channels={"web"}}}}))
            local out, err = h.call("query", {published={}})
            test.is_nil(err,tostring(err))
            test.eq(#out.items,1)
        end)
        test.it("refuses restoring a document incompatible with the current form", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", {declaration={aspects={{namespace="core",attributes={{code="mutable",type="kickside.pim.types:text"}}}}}}))
            local made=steps.one(h,{product={sku="RESTORE"},create={},set={{attr="core.mutable",value="word"}}})
            test.eq(made.outcome,"created")
            test.eq(steps.one(h,{product={id=made.product_id},expect_version="any",delete=true}).outcome,"updated")
            assert(h.call("apply_schema", {declaration={aspects={{namespace="core",attributes={{code="mutable",type="kickside.pim.types:integer",index="number"}}}}}}))
            steps.rebuilt(h)
            local restored=steps.one(h,{product={id=made.product_id},expect_version="any",restore=true})
            test.eq(restored.outcome,"invalid")
        end)
    end)
end
return {run=test.run_cases(define)}
