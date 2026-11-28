-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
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
        test.it("uses product and published-only publication seeks on both engines",function()
            local h=fixture.catalog();local db=assert(database.open());local tx=assert(db:begin())
            if db:type()=="postgres" then assert(tx:execute("SET LOCAL enable_seqscan=off",{})) end
            local explain=db:type()=="sqlite" and "EXPLAIN QUERY PLAN " or "EXPLAIN "
            local plan=json.encode(assert(tx:query(explain.."SELECT p.channel,p.release_id,p.state,r.hash FROM kickside_pim_publication p LEFT JOIN kickside_pim_release r ON r.catalog_id=p.catalog_id AND r.release_id=p.release_id WHERE p.catalog_id=$1 AND p.product_id=$2",{h.id,"2000"})))
            if db:type()=="sqlite" then test.not_nil(plan:find("catalog_id=? AND product_id=?",1,true),plan)
            else test.not_nil(plan:find("kickside_pim_publication_product",1,true),plan);test.not_nil(plan:find("product_id =",1,true),plan) end
            local channel=json.encode(assert(tx:query(explain.."SELECT product_id FROM kickside_pim_publication WHERE catalog_id=$1 AND channel=$2 AND state='published' ORDER BY product_id LIMIT $3",{h.id,"web",50})))
            test.not_nil(channel:find("kickside_pim_publication_published",1,true),channel)
            assert(tx:rollback());assert(db:release())
        end)
        test.it("preserves registered catalog provenance across a sweep",function()
            local h=fixture.catalog({bare=true})
            retain_global_rows()
            local recovered,rerr=h.executor:call("app:pim_call",{op="create",request={idempotency_key="fixture",title="Fixture catalog"}})
            test.is_nil(rerr,tostring(rerr));test.eq(recovered.catalog_id,h.id)
            local out,err=h.call("apply_schema",{declaration=fixture.DECLARATION,idempotency={namespace="initial",key="schema"}})
            test.is_nil(err,tostring(err));test.not_nil(out)
            local db=assert(database.open())
            test.eq(#assert(db:query("SELECT token FROM kickside_pim_creation WHERE component_id=$1",{h.id})),1)
            assert(db:release())
        end)
        test.it("leaves an idle catalog checkpoint unchanged across retention passes", function()
            local h = fixture.catalog()
            local db = assert(database.open())
            local function checkpoint()
                return assert(db:query("SELECT retention_after FROM kickside_pim_catalog WHERE catalog_id=$1", { h.id }))[1].retention_after
            end
            local prior = checkpoint()
            for _ = 1, 2 do
                retain_global_rows()
                test.eq(checkpoint(), prior)
            end
            assert(db:release())
        end)
    end)
end
return {run=test.run_cases(define)}
