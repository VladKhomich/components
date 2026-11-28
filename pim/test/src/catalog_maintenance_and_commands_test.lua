-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local catalog_fixture = require("catalog_fixture")
local steps = require("steps")
local values = require("values")
local time = require("time")
local types = require("types")
local database = require("database")

local component = require("component")
local funcs = require("funcs")
local registry = require("registry")
local json=require("json")

local function define()
    test.describe("catalog maintenance and commands", function()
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
            test.is_true(row.expires_at < time.now():utc():add(91 * 86400 * time.SECOND):format_rfc3339())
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
            test.is_true(rows[1].expires_at < time.now():utc():add(91 * 86400 * time.SECOND):format_rfc3339())
        end)
        test.it("caps retained proposal count per catalog",function()
            local h=fixture.catalog()
            test.eq(steps.one(h,{product={sku="QUOTA"},create={}}).outcome,"created")
            assert(h.call("apply_schema", { declaration = { policy = { proposal_count = 2 } } }))
            for n = 1, 2 do
                local made = assert(h.call("propose", { items = {{ product = { sku = "QUOTA" }, status = "draft" }},
                    provenance = { number = n } }))
                test.not_nil(made.proposal_id)
            end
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
        test.it("refuses proposals after Component removes the catalog", function()
            local h = fixture.catalog()
            test.eq(steps.one(h, { product = { sku = "CLOSED" }, create = {} }).outcome, "created")
            catalog_fixture.delete(h)
            local out, err = h.call("propose", { items = { { product = { sku = "CLOSED" }, status = "draft" } } })
            test.is_nil(out)
            test.eq(assert(err):kind(), errors.PERMISSION_DENIED)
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
