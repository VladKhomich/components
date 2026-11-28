-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
local clock=require("clock")
local funcs=require("funcs")
local json=require("json")
local time = require("time")
-- This binding uses the production owner and global queues with a fixture-scoped catalog page.
local function retain_global_rows()
    local out, err = fixture.retain()
    assert(out and out.success, tostring(err or (out and out.error)))
end

local function define()
    test.describe("catalog creation and receipt retention",function()
        test.it("keeps a pending creation request exclusive and renews it on replay", function()
            local h = fixture.catalog({ bare = true })
            local request = { idempotency_key = "renew", title = "Renew", parent_id = "missing-" .. h.id }
            local _, refused = h.call("create", request)
            test.eq(assert(refused):details().code, "catalog_create_failed")

            local function reservation()
                local db = assert(database.open())
                local rows = assert(db:query("SELECT token,reserved_at FROM kickside_pim_creation WHERE request LIKE $1",
                    { "%" .. request.parent_id .. "%" }))
                assert(db:release())
                test.eq(#rows, 1)
                return assert(rows[1])
            end

            local original = reservation()
            local competing, conflict = h.call("create", {
                idempotency_key = request.idempotency_key, title = "Different", parent_id = request.parent_id,
            })
            test.is_nil(competing)
            test.eq(assert(conflict):kind(), errors.CONFLICT)
            test.eq(conflict:details().code, "idempotency_conflict")
            time.after("1s"):receive()
            local retried, retry_err = h.call("create", request)
            test.is_nil(retried)
            test.eq(assert(retry_err):details().code, "catalog_create_failed")
            local renewed = reservation()
            test.eq(renewed.token, original.token)
            test.is_true(renewed.reserved_at > original.reserved_at)
        end)
        test.it("reclaims aged reservations from denied catalog registrations",function()
            local h=fixture.catalog()
            local parent = "missing-parent-" .. h.id
            local pattern = "%" .. parent .. "%"
            for n=1,3 do
                local out,err=h.executor:call("app:pim_call",{op="create",request={idempotency_key="denied-"..n,parent_id=parent,title="Denied"}})
                test.is_nil(out);test.not_nil(err)
            end
            local db=assert(database.open())
            test.eq(tonumber(assert(db:query("SELECT COUNT(*) AS n FROM kickside_pim_creation WHERE request LIKE $1",{pattern}))[1].n),3)
            assert(db:execute("UPDATE kickside_pim_creation SET reserved_at='2000-01-01T00:00:00Z' WHERE request LIKE $1",{pattern}))
            assert(db:release());retain_global_rows()
            db=assert(database.open())
            local n=tonumber(assert(db:query("SELECT COUNT(*) AS n FROM kickside_pim_creation WHERE request LIKE $1",{pattern}))[1].n)
            assert(db:release());test.eq(n,0)
        end)
        test.it("uses product and published-only publication seeks on both engines",function()
            local h=fixture.catalog();local db=assert(database.open());local tx=assert(db:begin())
            -- An empty catalog lets PostgreSQL cost every owner-only index as a
            -- one-row seek. Model the reviewed large catalog before costing it.
            assert(tx:execute([[WITH RECURSIVE ids(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM ids WHERE n<4000)
                INSERT INTO kickside_pim_publication(catalog_id,channel,product_id,release_id,state,seq,updated_at)
                SELECT $1,'web',CAST(n AS TEXT),CAST(n AS TEXT),'published',1,'2000-01-01T00:00:00Z' FROM ids]],{h.id}))
            assert(tx:execute("ANALYZE kickside_pim_publication",{}))
            if db:type()=="postgres" then assert(tx:execute("SET LOCAL enable_seqscan=off",{})) end
            local explain=db:type()=="sqlite" and "EXPLAIN QUERY PLAN " or "EXPLAIN "
            local plan=json.encode(assert(tx:query(explain.."SELECT p.channel,p.release_id,p.state,r.hash FROM kickside_pim_publication p LEFT JOIN kickside_pim_release r ON r.catalog_id=p.catalog_id AND r.release_id=p.release_id WHERE p.catalog_id=$1 AND p.product_id=$2",{h.id,"2000"})))
            if db:type()=="sqlite" then test.not_nil(plan:find("catalog_id=? AND product_id=?",1,true),plan)
            else test.not_nil(plan:find("kickside_pim_publication_product",1,true),plan);test.not_nil(plan:find("product_id =",1,true),plan) end
            local channel=json.encode(assert(tx:query(explain.."SELECT product_id FROM kickside_pim_publication WHERE catalog_id=$1 AND channel=$2 AND state='published' ORDER BY product_id LIMIT $3",{h.id,"web",50})))
            test.not_nil(channel:find("kickside_pim_publication_published",1,true),channel)
            assert(tx:rollback());assert(db:release())
        end)
        test.it("preserves registered catalog provenance when a reservation ages",function()
            local h=fixture.catalog({bare=true})
            local db=assert(database.open())
            assert(db:execute("UPDATE kickside_pim_creation SET reserved_at='2000-01-01T00:00:00Z' WHERE component_id=$1",{h.id}))
            assert(db:release());retain_global_rows()
            db=assert(database.open())
            test.eq(#assert(db:query("SELECT token FROM kickside_pim_creation WHERE component_id=$1 AND reserved_at IS NULL",{h.id})),1)
            assert(db:release())
            local recovered,rerr=h.executor:call("app:pim_call",{op="create",request={idempotency_key="fixture",title="Fixture catalog"}})
            test.is_nil(rerr,tostring(rerr));test.eq(recovered.catalog_id,h.id)
            local out,err=h.call("apply_schema",{declaration=fixture.DECLARATION,idempotency={namespace="initial",key="schema"}})
            test.is_nil(err,tostring(err));test.not_nil(out)
            db=assert(database.open())
            test.eq(#assert(db:query("SELECT token FROM kickside_pim_creation WHERE component_id=$1",{h.id})),1)
            assert(db:release())
        end)
        test.it("reclaims expired receipts whose catalog is absent",function()
            local db=assert(database.open())
            assert(db:execute("INSERT INTO kickside_pim_receipt VALUES('orphaned-receipt-catalog','late','hash','{}',0,0,1,'2000-01-01T00:00:00Z')",{}));assert(db:release())
            retain_global_rows();db=assert(database.open())
            test.eq(#assert(db:query("SELECT marker FROM kickside_pim_receipt WHERE catalog_id='orphaned-receipt-catalog'",{})),0);assert(db:release())
        end)
        test.it("leaves an idle catalog checkpoint unchanged across retention passes", function()
            local h = fixture.catalog()
            local db = assert(database.open())
            local previous = database.retention_position(db)
            local function checkpoint()
                return assert(db:query("SELECT retention_after FROM kickside_pim_catalog WHERE catalog_id=$1", { h.id }))[1].retention_after
            end
            local prior = checkpoint()
            for _ = 1, 3 do
                assert(database.set_retention_position(db, { catalog_id = h.id, inclusive = 1, product_after = "" }))
                local result = assert(funcs.call("kickside.pim.jobs:owner", {}))
                test.is_true(result.success, tostring(result.error))
                test.is_true(result.catalogs > 0)
                test.eq(checkpoint(), prior)
            end
            assert(database.set_retention_position(db, previous))
            assert(db:release())
        end)
    end)
end
return {run=test.run_cases(define)}
