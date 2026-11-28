-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local portable=require("portable")
local fs=require("fs")
local policy=require("policy")
local fixture=require("fixture")
local catalog_fixture=require("catalog_fixture")
local json=require("json")
local function define()
    test.describe("portable input and operating limits",function()
        test.it("discovers all 51 readable catalogs through continuation and exact summary",function()
            local h=fixture.catalog()
            local expected:{[string]:boolean}={[h.id]=true}
            for n=1,50 do
                local out=assert(h.call("create",{idempotency_key="catalog-page-"..n,title="Catalog "..n}))
                expected[out.catalog_id]=true
            end
            local seen:{[string]:boolean}={}
            local after:integer?=nil
            repeat
                local page=assert(h.call("list",{limit=13,after=after}))
                for _,row in ipairs(page.catalogs) do test.is_nil(seen[row.catalog_id]);seen[row.catalog_id]=true end
                after=page.after
            until after==nil
            local count=0
            for id in pairs(expected) do test.eq(seen[id],true);count=count+1 end
            test.eq(count,51)
            for id in pairs(expected) do
                local summary=assert(h.executor:call("app:pim_call",{op="get_catalog",catalog_id=id}))
                test.eq(summary.catalog_id,id);test.eq(summary.access.admin,true)
            end
            test.eq(count,51)
            local other=fixture.catalog()
            local denied,err=other.executor:call("app:pim_call",{op="get_catalog",catalog_id=h.id})
            test.is_nil(denied);test.not_nil(err)
        end)
        test.it("keeps a fresh proposal within its configured quota",function()
            local h=fixture.catalog()
            fixture.boot(h)
            assert(h.call("apply_schema",{declaration={policy={proposal_days=7,proposal_count=1,proposal_bytes=1024}}}))
            local request={items={{product={sku="RDG"},set={{attr="core.care",value="proposal"}}}}}
            assert(h.call("propose",request))
            local refused,err=h.call("propose",request)
            test.is_nil(refused);test.not_nil(err)
            test.is_true(assert(fixture.retain()).success)
            local current = assert(h.call("list_proposals", { status = "pending" }))
            test.eq(#current.proposals, 1)
            local _, still_full = h.call("propose", request)
            test.eq(assert(still_full):details().code, "proposal_limit")

            local empty = fixture.catalog()
            fixture.boot(empty)
            assert(empty.call("apply_schema", { declaration = { policy = { proposal_days = 7, proposal_bytes = 1024 } } }))
            local large, limit = empty.call("propose", {
                items = {{ product = { sku = "RDG" }, set = {{ attr = "core.care", value = string.rep("x", 1100) }} }},
            })
            test.is_nil(large)
            test.eq(assert(limit):details().code, "proposal_budget_exceeded")
        end)
        test.it("refuses oversized portable product chunks before importing a row", function()
            local source = fixture.catalog({ bare = true })
            assert(source.call("apply", { items = { { product = { sku = "PORTABLE" }, create = {} } } }))
            for _, content in ipairs({
                string.rep(" ", portable.BYTES + 1),
                string.rep(" ", portable.LINE_BYTES + 1),
                string.rep("\n", portable.LINES + 1),
            }) do
                local exported, path = catalog_fixture.export(source.call)
                test.is_true(exported.success)
                local storage = assert(fs.get("app:exports"))
                assert(storage:writefile(path .. "/data/products-000001.jsonl", content))
                local h = fixture.catalog({ bare = true })
                local result, err = h.call("portable", { method = "import_into",
                    args = { storage_id = "app:exports", path = path } })
                test.is_nil(err, tostring(err))
                test.is_false(result.success)
                test.eq(result.kind, errors.INVALID, json.encode(result))
                test.eq(result.details.code, "import_chunk_limit")
                test.eq(#assert(h.call("query", {})).items, 0)
            end
        end)
        test.it("rejects depth and structural width before JSON decoding",function()
            test.not_nil(portable.structure(string.rep('[',25)..'0'..string.rep(']',25)))
            test.not_nil(portable.structure('['..string.rep('0,',70000)..'0]'))
            test.is_nil(portable.structure('{"quoted":"[\\\"{", "value":false}'))
        end)
        test.it("derives each retention cutoff from the same supplied time", function()
            local now = 100000000
            local windows = {
                audit_days = 8, trash_days = 1, tombstone_days = 2, proposal_days = 3,
                completed_work_days = 4, abandoned_work_days = 5, import_days = 6, pending_creation_days = 7,
            }
            local cutoffs = policy.cutoffs(windows, now)
            test.eq(cutoffs.audit, now - 8 * 86400)
            test.eq(cutoffs.trash, now - 86400)
            test.eq(cutoffs.tombstone, now - 2 * 86400)
            test.eq(cutoffs.proposal, now - 3 * 86400)
            test.eq(cutoffs.release_job, now - 4 * 86400)
            test.eq(cutoffs.release_abandoned, now - 5 * 86400)
            test.eq(cutoffs.import_work, now - 6 * 86400)
            test.eq(cutoffs.import_map, cutoffs.import_work)
            test.eq(cutoffs.pending_creation, now - 7 * 86400)
        end)
        test.it("makes a scheduled asset eligible at its lease boundary", function()
            local due = "2030-05-01T12:15:00Z"
            test.is_false(policy.asset_reap_due(nil, due))
            test.is_false(policy.asset_reap_due(due, "2030-05-01T12:14:59Z"))
            test.is_true(policy.asset_reap_due(due, due))
            test.is_true(policy.asset_reap_due(due, "2030-05-01T12:15:01Z"))
        end)
        test.it("validates operating windows, quotas and bounded execution",function()
            test.is_nil(policy.check("proposal_days",7))
            test.is_nil(policy.check("maintenance_rows",50))
            test.not_nil(policy.check("maintenance_rows",501))
            test.not_nil(policy.check("proposal_bytes",4194305))
            test.not_nil(policy.check("pending_creation_days",0))
        end)
    end)
end
return {run=test.run_cases(define)}
