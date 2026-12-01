-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
local json=require("json")
local time = require("time")
local creation_repo = require("creation_repo")
local retention = require("retention")
local function define()
    test.describe("catalog creation and receipt retention",function()
        test.it("keeps a pending creation request exclusive and renews it on replay", function()
            local h = fixture.catalog({ bare = true })
            local request = { idempotency_key = "renew", title = "Renew", parent_id = "missing-" .. h.id }
            local _, refused = h.call("create", request)
            test.eq(assert(refused):details().code, "catalog_create_failed")

            local function reservation()
                local db = assert(database.open())
                local rows = assert(db:query("SELECT component_id,token,reserved_at FROM kickside_pim_creation WHERE request LIKE $1",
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
            local reserved = assert(time.parse(time.RFC3339, original.reserved_at))
            local next_second = reserved:add(time.SECOND)
            local remaining = next_second:unix_nano() - time.now():unix_nano()
            if remaining > 0 then time.after(tostring(remaining) .. "ns"):receive() end
            local retried, retry_err = h.call("create", request)
            test.is_nil(retried)
            test.eq(assert(retry_err):details().code, "catalog_create_failed")
            local renewed = reservation()
            test.eq(renewed.token, original.token)
            test.is_true(renewed.reserved_at > original.reserved_at)
            local function expire(before)
                local removed, err = database.with_tx("expire denied creation", function(tx)
                    local row = { component_id = renewed.component_id, token = renewed.token }
                    return creation_repo.expire(tx, row, false, before)
                end)
                assert(not err, tostring(err))
                return removed
            end
            test.is_false(expire(renewed.reserved_at))
            local now = assert(time.parse(time.RFC3339, renewed.reserved_at)):unix() + 1
            local candidates = assert(database.with_db(function(db)
                return creation_repo.stale(db, retention.at(now), 500)
            end))
            local found = false
            for _, row in ipairs(candidates) do
                if row.component_id == renewed.component_id then
                    test.eq(row.token, renewed.token)
                    found = true
                end
            end
            test.is_true(found)
            test.is_true(expire(retention.at(now)))
            local rows = assert(database.with_db(function(db)
                return db:query("SELECT component_id FROM kickside_pim_creation WHERE component_id=$1", { renewed.component_id })
            end))
            test.eq(#rows, 0)
        end)
        test.it("uses product and published-only publication seeks on both engines", function()
            local h = fixture.catalog({ bare = true })
            assert(h.call("apply_schema", { declaration = { channels = { { id = "web", requirements = {} } } } }))
            local creates = {}
            for i = 1, 24 do creates[i] = { product = { sku = "publication-plan-" .. i }, create = {} } end
            local created = assert(h.call("apply", { items = creates }))
            local releases, withdrawals = {}, {}
            for i, outcome in ipairs(created.outcomes) do
                test.eq(outcome.outcome, "created")
                local product = { id = outcome.product_id }
                releases[i] = { product = product, expect_version = 1, channels = { "web" } }
                if i > 1 then withdrawals[#withdrawals + 1] = { product = product, channels = { "web" } } end
            end
            test.is_true(assert(h.call("release", { items = releases })).applied)
            test.is_true(assert(h.call("withdraw", { items = withdrawals })).applied)

            local db = assert(database.open())
            local tx = assert(db:begin())
            local sqlite = db:type() == "sqlite"
            if not sqlite then
                assert(tx:execute("ANALYZE kickside_pim_publication", {}))
                assert(tx:execute("SET LOCAL enable_seqscan=off", {}))
            end
            local explain = sqlite and "EXPLAIN QUERY PLAN " or "EXPLAIN "
            local plan = json.encode(assert(tx:query(explain .. [[SELECT p.channel,p.release_id,p.state,r.hash
                FROM kickside_pim_publication p LEFT JOIN kickside_pim_release r
                  ON r.catalog_id=p.catalog_id AND r.release_id=p.release_id
                WHERE p.catalog_id=$1 AND p.product_id=$2]], { h.id, created.outcomes[1].product_id })))
            if sqlite then
                test.not_nil(plan:find("catalog_id=? AND product_id=?", 1, true), plan)
            else
                test.not_nil(plan:find("kickside_pim_publication_product", 1, true), plan)
                test.not_nil(plan:find("product_id =", 1, true), plan)
            end
            -- This probe checks that the ordered partial-index seek is available.
            if not sqlite then assert(tx:execute("SET LOCAL enable_bitmapscan=off", {})) end
            local channel = json.encode(assert(tx:query(explain .. [[SELECT product_id FROM kickside_pim_publication
                WHERE catalog_id=$1 AND channel=$2 AND state='published' ORDER BY product_id LIMIT $3]],
                { h.id, "web", 50 })))
            test.not_nil(channel:find("kickside_pim_publication_published", 1, true), channel)
            assert(tx:rollback())
            assert(db:release())
        end)
        test.it("preserves registered catalog provenance on creation replay",function()
            local h=fixture.catalog({bare=true})
            local recovered,rerr=h.executor:call("app:pim_call",{op="create",request={idempotency_key="fixture",title="Fixture catalog"}})
            test.is_nil(rerr,tostring(rerr));test.eq(recovered.catalog_id,h.id)
            local out,err=h.call("apply_schema",{declaration=fixture.DECLARATION,idempotency={namespace="initial",key="schema"}})
            test.is_nil(err,tostring(err));test.not_nil(out)
            local db=assert(database.open())
            local rows = assert(db:query("SELECT token,reserved_at FROM kickside_pim_creation WHERE component_id=$1",{h.id}))
            test.eq(#rows, 1)
            local stale = assert(creation_repo.stale(db, retention.at(time.now():unix() + retention.DAY), 500))
            for _, row in ipairs(stale) do test.is_false(row.component_id == h.id) end
            assert(db:release())
        end)
    end)
end
return {run=test.run_cases(define)}
