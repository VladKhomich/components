-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local fixture = require("fixture")
local catalog_fixture = require("catalog_fixture")
local identity = require("identity")
local faults = require("faults")
local test = require("test")
local channel = require("channel")
local funcs = require("funcs")
local process = require("process")
local time = require("time")

local function define()
    test.describe("committed event waits", function()
        test.it("returns an event committed before the thread subscription", function()
            local h = fixture.catalog()
            local hub = process.registry.lookup("user." .. h.actor:id())
            test.is_nil(hub)
            local result = assert(h.call("apply", { items = {
                { product = { sku = "COMMITTED" }, create = {} },
            } }))
            test.eq(result.outcomes[1].outcome, "created")
            local events = assert(h.call("events", {})).events
            local event = events[#events]
            test.eq(event.seq, result.seq)
            local committed = fixture.watch_thread(h, assert(event.subject), 0)
            test.eq(committed(), event.seq)
        end)
    end)

    test.describe("Threads failures through catalog commands", function()
        test.it("returns the append refusal and leaves the idempotent command retryable", function()
            local h = fixture.catalog()
            faults.arm(h.id, "append")
            local request = { idempotency = { namespace = "test", key = "append-fault" }, items = { { product = { sku = "RETRY" }, create = {} } } }
            local result, err = h.call("apply", request)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "append_failed")

            local product, read_err = h.call("get", { product = { sku = "RETRY" } })
            test.is_nil(product)
            test.eq(assert(read_err):kind(), errors.NOT_FOUND)
            local committed = assert(h.call("apply", request))
            test.eq(committed.outcomes[1].outcome, "created")
            test.eq(assert(h.call("apply", request)).seq, committed.seq)
        end)

        test.it("refuses to adopt a catalog registered without PIM creation provenance", function()
            local h = fixture.catalog({ bare = true })
            catalog_fixture.delete(h)
            local registered = assert(h.call("register_component", {
                component_id = h.id,
                impl_id = "kickside.pim.binding:catalog",
                meta = { title = "Fixture catalog" },
            }))
            test.is_true(registered.success, tostring(registered.error))
            local created, err = h.call("create", { idempotency_key = "fixture", title = "Fixture catalog" })
            test.is_nil(created)
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.eq(err:details().code, "idempotency_conflict")
        end)

        test.it("replays a product command whose committed append lost its projection acknowledgement", function()
            local h = fixture.catalog()
            faults.arm(h.id, "acknowledgement")
            local request = {
                idempotency = { namespace = "test", key = "projection-replay" },
                items = { { product = { sku = "ACK" }, create = {} } },
            }
            local result, err = h.call("apply", request)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "projection_behind")
            test.is_true(err:retryable())
            local replay = assert(h.call("apply", request))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].outcome, "created")
            local product = assert(h.call("get", { product = { sku = "ACK" } })).product
            test.eq(product.version, 1)
            test.eq(product.product_id, replay.outcomes[1].product_id)
        end)

        test.it("returns a retryable version conflict and replays the caller's successful retry", function()
            local h = fixture.catalog()
            local before = #fixture.events(h)
            faults.arm(h.id, "version_conflict")
            local request = { idempotency = { namespace = "test", key = "version-conflict" },
                items = { { product = { sku = "RETRY-VERSION" }, create = {} } } }
            local result, err = h.call("apply", request)
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.is_true(err:retryable())
            test.eq(err:details().code, "catalog_changed")
            test.eq(err:details().reason, "version_mismatch")
            test.eq(#fixture.events(h), before)
            local _, missing = h.call("get", { product = { sku = "RETRY-VERSION" } })
            test.eq(assert(missing):kind(), errors.NOT_FOUND)
            local committed = assert(h.call("apply", request))
            test.eq(committed.outcomes[1].outcome, "created")
            local replay = assert(h.call("apply", request))
            test.is_true(replay.replayed)
            test.eq(replay.seq, committed.seq)
            test.eq(replay.outcomes[1].product_id, committed.outcomes[1].product_id)
            test.eq(#fixture.events(h), before + 1)
        end)

        test.it("returns a public metadata refusal from the post-commit hook", function()
            local result, err = funcs.call("kickside.pim.binding:projection_committed", {})
            test.is_nil(result)
            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(err:details().code, "catalog_id_required")
        end)

        test.it("acknowledges a committed product when its metadata notification is refused", function()
            local h = fixture.catalog()
            local topic = "meta_refused:" .. h.id
            local publication = assert(process.listen(topic))
            faults.arm(h.id, "meta_refused", nil, { pid = tostring(process.pid()), topic = topic })
            local written = assert(h.call("apply", { items = { { product = { sku = "META" }, create = {} } } }))
            local observed = channel.select({ publication:case_receive(), time.after("10s"):case_receive() })
            process.unlisten(publication)
            test.eq(observed.channel, publication, "realtime refused the committed metadata notification")
            test.eq(written.outcomes[1].outcome, "created")
            test.eq(assert(h.call("get", { product = { sku = "META" } })).product.product_id, written.outcomes[1].product_id)
            test.eq(tonumber(assert(h.call("component_meta", {})).product_count), 1)
        end)

        test.it("keeps a registered catalog unusable when initial Threads setup fails", function()
            local h = fixture.catalog({ bare = true })
            local key = "interrupted"
            local id = assert(identity.catalog_id(h.actor:id(), key))
            faults.arm(id, "ensure")
            local created, err = h.call("create", { idempotency_key = key })
            test.is_nil(created)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "thread_ensure_failed")

            local function call(op, request)
                return h.executor:call("app:pim_call", { op = op, catalog_id = id, request = request })
            end
            for _, op in ipairs({ "get_catalog", "get_schema", "apply_schema" }) do
                local result, unavailable = call(op, op == "apply_schema" and { declaration = {} } or {})
                test.is_nil(result, op)
                test.eq(assert(unavailable):details().code, "catalog_not_initialized", op)
            end
            local same_key, conflict = h.call("create", { idempotency_key = key })
            test.is_nil(same_key)
            test.eq(assert(conflict):details().code, "catalog_not_initialized")
            local retried = assert(h.call("create", { idempotency_key = "new-key" }))
            test.eq(retried.generation, 1)
            test.is_true(retried.catalog_id ~= id)
            test.is_true(assert(call("delete_component", {})).success)
        end)
    end)
end

return { run = test.run_cases(define) }
