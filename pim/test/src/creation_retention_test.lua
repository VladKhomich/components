-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test=require("test")
local fixture=require("fixture")
local database = require("database")
local json=require("json")
local function define()
    test.describe("catalog creation and receipt retention",function()
        test.it("lets a corrected request reuse a key after registration fails", function()
            local h = fixture.catalog({ bare = true })
            local failed, refused = h.call("create", {
                idempotency_key = "renew", title = "Original", parent_id = "missing-" .. h.id,
            })
            test.is_nil(failed)
            test.eq(assert(refused):details().code, "catalog_create_failed")
            local registrations = assert(h.call("catalog_registrations", {}))
            test.eq(#registrations, 1)
            test.eq(registrations[1], h.id)

            local request = { idempotency_key = "renew", title = "Corrected" }
            local created = assert(h.call("create", request))
            test.is_false(created.replayed)
            test.eq(created.generation, 1)
            local replay = assert(h.call("create", request))
            test.is_true(replay.replayed)
            test.eq(replay.catalog_id, created.catalog_id)

            local competing, conflict = h.call("create", { idempotency_key = "renew", title = "Different" })
            test.is_nil(competing)
            test.eq(assert(conflict):kind(), errors.CONFLICT)
            test.eq(conflict:details().code, "idempotency_conflict")
            test.eq(#assert(h.call("catalog_registrations", {})), 2)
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
        test.it("replays the registered request after the catalog schema changes", function()
            local h = fixture.catalog({ bare = true })
            local request = { idempotency_key = "fixture", title = "Fixture catalog" }
            local first = assert(h.call("create", request))
            test.is_true(first.replayed)
            test.eq(first.catalog_id, h.id)
            test.eq(first.generation, 1)
            assert(h.call("apply_schema", { declaration = fixture.DECLARATION, idempotency = { namespace = "initial", key = "schema" } }))
            test.eq(assert(h.call("get_schema", {})).schema_generation, 2)

            local replay = assert(h.call("create", request))
            test.is_true(replay.replayed)
            test.eq(replay.catalog_id, h.id)
            test.eq(replay.generation, 1)
            local altered, conflict = h.call("create", {
                idempotency_key = request.idempotency_key, title = request.title, declaration = fixture.DECLARATION,
            })
            test.is_nil(altered)
            test.eq(assert(conflict):kind(), errors.CONFLICT)
            test.eq(conflict:details().code, "idempotency_conflict")
        end)
    end)
end
return {run=test.run_cases(define)}
