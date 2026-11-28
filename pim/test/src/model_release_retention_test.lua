-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
local clock=require("clock")
local funcs=require("funcs")
local json=require("json")
local function define()
    test.describe("model release retention and cleanup",function()
        test.it("finishes a fresh model release whose children are already published",function()
            local h=fixture.catalog();fixture.boot(h)
            local p=assert(h.call("get",{product={sku="RDG-moss-40"}})).product
            assert(h.call("release",{items={{product={id=p.product_id},expect_version=p.version,channels={"web"}}}}))
            for attempt=1,2 do
                local model=assert(h.call("get",{product={sku="RDG"}})).product
                local out=assert(h.call("release",{items={{product={id=model.product_id},expect_version=model.version,channels={"web"}}},idempotency={namespace="fresh",key=tostring(attempt)}}))
                local request=out.outcomes[1].request_id
                for _=1,200 do
                    local db=assert(database.open())
                    local row=assert(db:query("SELECT done FROM kickside_pim_release_job WHERE catalog_id=$1 AND request_id=$2",{h.id,request}))[1]
                    assert(db:release())
                    if tonumber(row.done)==1 then break end
                    require("time").after("50ms"):receive()
                end
                local db=assert(database.open())
                local row=assert(db:query("SELECT done FROM kickside_pim_release_job WHERE catalog_id=$1 AND request_id=$2",{h.id,request}))[1]
                assert(db:release());test.eq(tonumber(row.done),1)
            end
        end)
        test.it("expires abandoned release tasks by their creation age",function()
            local h=fixture.catalog()
            local db=assert(database.open())
            local _,err=db:execute([[INSERT INTO kickside_pim_release_job(catalog_id,request_id,model_id, version,root,identity,job_id,after_product,done,created_at)
                VALUES($1,'abandoned','model',1,1,'{}','missing','',0,'2000-01-01T00:00:00Z')]],{h.id})
            assert(db:release());test.is_nil(err,tostring(err))
            assert(fixture.retain())
            db=assert(database.open())
            local rows=assert(db:query("SELECT request_id FROM kickside_pim_release_job WHERE catalog_id=$1",{h.id}))
            assert(db:release());test.eq(#rows,0)
        end)
        test.it("finishes the protected release pages across eleven catalogs",function()
            local h=fixture.catalog()
            local db=assert(database.open());local compiled=assert(database.catalog(db,h.id)).compiled
            local previous = database.retention_position(db)
            local prefix = "protected-release-" .. h.id .. "-"
            compiled.policy={audit_days=1}
            local tx=assert(db:begin())
            for c=1,11 do
                local id=prefix..string.format("%02d",c)
                assert(tx:execute([[WITH source AS (SELECT * FROM kickside_pim_catalog WHERE catalog_id=$1) INSERT INTO kickside_pim_catalog(catalog_id,generation,compiled,digest,layout_digest,item_table,applied_seq,product_count,item_count,trashed_count,tombstone_floor_seq,created_at,updated_at,retention_after)
                    SELECT $2,generation,$3,digest,layout_digest,item_table,applied_seq,0,0,0,0,created_at,updated_at,$4 FROM source]],{h.id,id,json.encode(compiled),json.encode({archives=c%2==0 and {release={at="2000-01-01T00:00:00Z",keys={"050"}}} or {}})}))
                for n=1,51 do
                    local key=string.format("%03d",n)
                    assert(tx:execute([[INSERT INTO kickside_pim_release(catalog_id,release_id,product_id,version,generation,snapshot,hash,channels,seq,created_at) VALUES($1,$2,$2,1,1,'{}','hash','[]',1,'2000-01-01T00:00:00Z')]],{id,key}))
                    assert(tx:execute([[INSERT INTO kickside_pim_publication(catalog_id,channel,product_id,release_id,state,seq,updated_at) VALUES($1,'web',$2,$2,'published',1,'2000-01-01T00:00:00Z')]],{id,key}))
                end
            end
            test.eq(tonumber(assert(tx:query("SELECT COUNT(*) AS n FROM kickside_pim_catalog WHERE catalog_id LIKE $1",{"protected-release-"..h.id.."%"}))[1].n),11)
            assert(database.set_retention_position(tx, {
                catalog_id = prefix, inclusive = 0, product_after = "",
            }))
            assert(tx:commit())
            local complete = 0
            for _ = 1, 40 do
                local out = assert(funcs.call("kickside.pim.jobs:owner", {}))
                test.is_true(out.success, tostring(out.error))
                for _, blocked in ipairs(out.blocked or {}) do
                    test.is_false(blocked.component_id:sub(1, #prefix) == prefix, tostring(blocked.error))
                end
                local checkpoints = assert(db:query(
                    "SELECT retention_after FROM kickside_pim_catalog WHERE catalog_id LIKE $1", { prefix .. "%" }))
                complete = 0
                for _, row in ipairs(checkpoints) do
                    local cursor = assert(json.decode(row.retention_after))
                    if cursor.complete and cursor.complete.release then
                        test.is_nil(cursor.archives.release)
                        complete = complete + 1
                    end
                end
                if complete == 11 then break end
                local position = database.retention_position(db)
                if position.catalog_id:sub(1, #prefix) ~= prefix then
                    position.catalog_id, position.inclusive = prefix, 0
                    assert(database.set_retention_position(db, position))
                end
            end
            local rows = assert(db:query("SELECT COUNT(*) AS n FROM kickside_pim_release WHERE catalog_id LIKE $1", { prefix .. "%" }))
            for _, name in ipairs({ "publication", "release", "catalog" }) do
                assert(db:execute("DELETE FROM kickside_pim_" .. name .. " WHERE catalog_id LIKE $1", { prefix .. "%" }))
            end
            assert(database.set_retention_position(db, previous))
            assert(db:release())
            test.eq(tonumber(rows[1].n), 561)
            test.eq(complete, 11, "every protected release scan must reach its last page")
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
