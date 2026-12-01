-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local retention = require("retention")
local test = require("test")
local time = require("time")
local trash_fixture = require("trash_fixture")
local types = require("types")

type Map = { [string]: unknown }

return { run = test.run_cases(function()
    test.describe("plugin feed retention", function()
        test.it("resets a bootstrapping replica when its deletion tombstone expires", function()
            local h = fixture.catalog()
            assert(h.call("apply_schema", { declaration = { policy = { trash_days = 1, tombstone_days = 1 } } }))
            local sku = "DELETED-DURING-BOOTSTRAP"
            local created = assert(h.call("apply", { items = { { product = { sku = sku }, create = { family = "footwear" } } } }))
            local victim = assert(created.outcomes[1].product_id)
            local items: { types.ApplyItem } = {}
            for i = 1, 201 do
                items[i] = { product = { sku = "REPLICA-" .. i }, create = { family = "footwear" } }
            end
            test.is_true(assert(h.call("apply", { items = items })).applied)
            assert(h.call("apply_schema", { declaration = { plugins = { { use = "app:state_plugin" } } } }))
            fixture.await_plugin_job(h, 3)
            test.eq(assert(h.call("plugin_context", { plugin = "app:state_plugin" })).lifecycle.state, "ready")

            local replica: { [string]: boolean } = {}
            local token: string? = nil
            local function pull(): Map
                return assert(h.call("plugin_feed", { plugin = "app:state_plugin", kind = "app:state_fold", token = token }))
            end
            local function commit(page: Map)
                for _, change in ipairs(page.changes) do
                    replica[change.product_id] = change.op == "upsert" and true or nil
                end
                token = page.token
            end

            local first = pull()
            test.is_true(first.bootstrap)
            test.is_false(first.done)
            test.is_nil(first.gap)
            commit(first)
            local bootstrap_token = token
            test.is_true(replica[victim])
            local ordinary = pull()
            test.is_true(ordinary.bootstrap)
            test.is_true(ordinary.done)
            test.is_nil(ordinary.gap)

            test.eq(trash_fixture.trash(h, sku), victim)
            local continuation = pull()
            test.is_nil(continuation.gap)
            test.is_true(continuation.bootstrap)
            test.is_true(continuation.done)
            test.eq(#continuation.changes, 3)
            local deletion = continuation.changes[3]
            test.eq(deletion.op, "delete")
            test.eq(deletion.product_id, victim)
            commit(continuation)

            local current = pull()
            test.is_nil(current.gap)
            test.is_false(current.bootstrap)
            test.eq(#current.changes, 0)
            test.is_nil(replica[victim])
            local count = 0
            for _ in pairs(replica) do count = count + 1 end
            test.eq(count, #items)
            local purged_at = time.now():unix() + 2 * retention.DAY
            retention.drain(purged_at)
            test.is_true(assert(h.call("settle", {})).done)
            retention.drain(purged_at + retention.DAY + 1)
            token = bootstrap_token
            local expired = pull()
            local last = first.changes[#first.changes]
            local public = assert(h.call("list_changes", { cursor = { seq = last.updated_seq, product_id = last.product_id } }))
            local floor = assert(public.gap).floor
            test.eq(assert(expired.gap).floor, floor)
            test.is_true(expired.bootstrap)
            test.eq(#expired.changes, 200)
            test.is_false(expired.done)
            test.eq(assert(pull().gap).floor, floor)
            replica = {}
            commit(expired)
            local final = pull()
            test.is_nil(final.gap)
            test.is_true(final.bootstrap)
            test.is_true(final.done)
            test.eq(#final.changes, 1)
            commit(final)
            test.is_nil(replica[victim])
            local rebuilt = 0
            for _ in pairs(replica) do rebuilt = rebuilt + 1 end
            test.eq(rebuilt, #items)
        end)
    end)
end) }
