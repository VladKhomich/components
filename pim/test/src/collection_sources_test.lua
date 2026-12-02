-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local database = require("database")
local release_repo = require("release_repo")
local retention = require("retention")
local time = require("time")

type Map = { [string]: unknown }
local function define()
    test.describe("collection sources", function()
        test.it("reports catalog configuration and access failures at flow scope", function()
            local h = fixture.catalog()
            local invalid = assert(h.call("pull", {}))
            test.eq(invalid.error.code, "invalid_config")
            test.eq(invalid.error.scope, "flow")
            local outsider = fixture.user(h)
            for _, op in ipairs({ "pull_products", "pull_proposals", "pull" }) do
                local denied = assert(outsider(op, { config = { channel = "web" } }))
                test.eq(denied.error.code, "permission_denied")
                test.eq(denied.error.scope, "flow")
            end
        end)

        test.it("reports a corrupt proposal as a provider error", function()
            local h = fixture.catalog()
            fixture.boot(h)
            assert(h.call("propose", { items = { { product = { sku = "RDG" },
                set = { { attr = "core.care", value = "Proposal" } } } } }))
            assert(database.with_tx("corrupt proposal", function(tx)
                return tx:execute("UPDATE kickside_pim_proposal SET items = $1 WHERE catalog_id = $2", { "{", h.id })
            end))
            local failed = assert(h.call("pull_proposals", {}))
            test.is_false(failed.success)
            test.eq(failed.error.code, "provider_error")
            test.eq(failed.error.scope, "provider")
            test.eq(failed.error.details.kind, errors.INTERNAL)
        end)

        test.it("replays a recent withdrawal and invalidates stale continuations after expiry", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local sku = "RDG-moss-40"
            local released = assert(h.call("release", { items = { { product = { sku = sku }, expect_version = 1, channels = { "web" } } } }))
            test.eq(released.outcomes[1].outcome, "released")
            local before = assert(h.call("pull", { config = { channel = "web" } }))
            test.eq(before.items[1].op, "upsert")
            local id = before.items[1].item_key
            assert(h.call("withdraw", { items = { { product = { sku = sku }, channels = { "web" } } } }))
            local withdrawal = assert(h.call("pull", { config = { channel = "web" }, cursor = before.next_cursor }))
            test.eq(withdrawal.items[1].op, "delete")
            test.eq(withdrawal.items[1].item_key, id)
            local replay = assert(h.call("pull", { config = { channel = "web" }, cursor = before.next_cursor }))
            test.is_true(replay.success)
            test.eq(replay.items[1].op, "delete")
            test.eq(replay.items[1].item_key, id)
            local caught_up = assert(h.call("pull", { config = { channel = "web" }, cursor = withdrawal.next_cursor }))
            test.is_true(caught_up.success)
            test.eq(#caught_up.items, 0)
            local function expire(before)
                return assert(database.with_tx("expire publication", function(tx)
                    return release_repo.prune_publications(tx, h.id, retention.at(before), 1)
                end))
            end
            local now = time.now():unix()
            test.eq(expire(now - retention.DAY), 0)
            test.eq(expire(now + retention.DAY), 1)
            local expired = assert(h.call("pull", { config = { channel = "web" }, cursor = before.next_cursor }))
            test.is_false(expired.success)
            test.eq(expired.error.code, "cursor_expired")
            test.eq(expired.error.scope, "flow")
            test.is_false(expired.error.retriable)
            local restart = assert(h.call("pull", { config = { channel = "web" } }))
            test.is_true(restart.success)
            test.eq(#restart.items, 0)
        end)

        test.it("pages older live publications and a later withdrawal", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local skus = { "RDG-moss-40", "RDG-moss-41", "RDG-moss-42" }
            for _, sku in ipairs(skus) do
                local out = assert(h.call("release", { items = {
                    { product = { sku = sku }, expect_version = 1, channels = { "web" } },
                } }))
                test.eq(out.outcomes[1].outcome, "released")
            end
            assert(h.call("withdraw", { items = {{ product = { sku = skus[3] }, channels = { "web" } }} }))
            local config = { channel = "web" }
            local first = assert(h.call("pull", { config = config, limit = 1 }))
            test.is_true(first.success)
            test.is_true(first.has_more)
            test.eq(first.items[1].op, "upsert")
            local second = assert(h.call("pull", { config = config, cursor = first.next_cursor, limit = 1 }))
            test.is_true(second.success, "a fresh consumer can page through publications older than the expiry boundary")
            test.eq(second.items[1].op, "upsert")
            test.is_true(second.has_more)
            local last = assert(h.call("pull", { config = config, cursor = second.next_cursor, limit = 1 }))
            test.is_true(last.success)
            test.is_false(last.has_more)
            test.eq(last.items[1].op, "delete")
            test.eq(assert(database.with_tx("expire withdrawn publication", function(tx)
                return release_repo.prune_publications(tx, h.id, retention.at(time.now():unix() + retention.DAY), 1)
            end)), 1)
            local expired = assert(h.call("pull", { config = config, cursor = second.next_cursor, limit = 1 }))
            test.is_false(expired.success)
            test.eq(expired.error.code, "cursor_expired")
            local restart = assert(h.call("pull", { config = config, limit = 1 }))
            test.is_true(restart.success)
            test.eq(restart.items[1].item_key, first.items[1].item_key)
            local rest = assert(h.call("pull", { config = config, cursor = restart.next_cursor, limit = 1 }))
            test.is_true(rest.success)
            test.eq(rest.items[1].item_key, second.items[1].item_key)
            test.is_false(rest.has_more)
        end)


        test.it("continues a product feed from its issued cursor", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local first = assert(h.call("pull_products", { limit = 1 }))
            test.is_true(first.success)
            test.is_true(first.has_more)
            local second = assert(h.call("pull_products", { cursor = first.next_cursor, limit = 1 }))
            test.is_true(second.success)
            test.is_true(first.items[1].item_key ~= second.items[1].item_key)
        end)

        test.it("resumes product pages across tied updates and emits deletes", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local ids: { [string]: boolean } = {}
            local cursor: unknown = nil
            for _ = 1, 20 do
                local page, err = h.call("pull_products", { cursor = cursor, limit = 1 })
                test.is_nil(err, tostring(err))
                test.is_true(page.success)
                for _, item in ipairs(page.items) do
                    test.is_false(ids[item.item_key] == true)
                    ids[item.item_key] = true
                    test.eq(item.op, "upsert")
                    test.not_nil(item.payload.values)
                    test.eq(item.item_key, item.payload.product_id)
                    test.eq(item.dedup_key, item.item_key .. ":" .. item.payload.updated_seq)
                    test.eq(item.source_version, string.format("%020d", item.payload.updated_seq))
                end
                cursor = page.next_cursor
                if not page.has_more then break end
            end
            local count = 0
            for _ in pairs(ids) do count = count + 1 end
            test.eq(count, 9)
            local applied = assert(h.call("apply", { items = { { product = { sku = "RDG-moss-40" }, expect_version = "any", delete = true } } }))
            local page = assert(h.call("pull_products", { cursor = cursor }))
            test.eq(#page.items, 1)
            test.eq(page.items[1].item_key, applied.outcomes[1].product_id)
            test.eq(page.items[1].op, "delete")
        end)
        test.it("pages contextual product values by family and aspect, then emits matching deletes", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local excluded = assert(h.call("apply", { items = { { product = { sku = "GENERIC" }, create = {} } } }))
            test.eq(excluded.outcomes[1].outcome, "created")
            local config = { families = { "footwear" }, aspects = { "core" } }
            local cursor: unknown = nil
            local seen: { [string]: boolean } = {}
            local count = 0
            repeat
                local page = assert(h.call("pull_products", { config = config, cursor = cursor, limit = 1 }))
                test.is_true(page.success)
                test.eq(#page.items, 1)
                local item = page.items[1]
                test.is_nil(seen[item.item_key])
                seen[item.item_key] = true
                count = count + 1
                test.eq(item.op, "upsert")
                test.eq(item.payload.family, "footwear")
                test.eq(item.payload.values["core.name"]["locale=en"], "Ridgeline hiking boot")
                for code in pairs(item.payload.values) do test.eq(code:sub(1, 5), "core.") end
                cursor = page.next_cursor
            until not page.has_more or count == 10
            test.eq(count, 9)
            local deleted = assert(h.call("apply", { items = {
                { product = { sku = "GENERIC" }, expect_version = 1, delete = true },
                { product = { sku = "RDG-moss-40" }, expect_version = 1, delete = true },
            } }))
            local page = assert(h.call("pull_products", { config = config, cursor = cursor, limit = 1 }))
            test.is_true(page.success)
            test.eq(#page.items, 1)
            test.eq(page.items[1].item_key, deleted.outcomes[2].product_id)
            test.eq(page.items[1].op, "delete")
            test.is_nil(page.items[1].payload)
            test.eq(#assert(h.call("pull_products", { config = config, cursor = page.next_cursor, limit = 1 })).items, 0)
        end)

        test.it("resumes pending proposals in creation order without losing timestamp ties", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local empty = assert(h.call("pull_proposals", {}))
            test.is_true(empty.success)
            test.eq(#empty.items, 0)
            test.is_false(empty.has_more)
            test.not_nil(empty.next_cursor)
            local cursor = empty.next_cursor
            local again = assert(h.call("pull_proposals", { cursor = cursor }))
            test.is_true(again.success)
            test.eq(again.next_cursor.created_at, cursor.created_at)
            test.eq(again.next_cursor.proposal_id, cursor.proposal_id)
            for i = 1, 3 do
                local out, err = h.call("propose", { items = { { product = { sku = "RDG" }, set = { { attr = "core.care", value = "Proposal " .. i } } } } })
                test.is_nil(err, tostring(err))
                test.not_nil(out.proposal_id)
            end
            local seen: { [string]: boolean } = {}
            for i = 1, 3 do
                local page, err = h.call("pull_proposals", { cursor = cursor, limit = 1 })
                test.is_nil(err, tostring(err))
                test.is_true(page.success)
                test.eq(#page.items, 1)
                local item = page.items[1]
                test.is_false(seen[item.item_key] == true)
                seen[item.item_key] = true
                test.eq(item.op, "upsert")
                test.eq(item.dedup_key, item.item_key)
                test.eq(item.source_version, item.item_key)
                test.eq(item.occurred_at, item.payload.created_at)
                test.eq(item.payload.status, "pending")
                test.eq(page.has_more, i < 3)
                cursor = page.next_cursor
            end
            local caught_up = assert(h.call("pull_proposals", { cursor = cursor, limit = 1 }))
            test.eq(#caught_up.items, 0)
            test.eq(caught_up.next_cursor.created_at, cursor.created_at)
            test.eq(caught_up.next_cursor.proposal_id, cursor.proposal_id)
        end)
    end)
end
return { run = test.run_cases(define) }
