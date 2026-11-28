-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local job_wait = require("job_wait")
local jobs = require("jobs")
local database = require("database")
local channel = require("channel")
local faults = require("faults")
local process = require("process")
local time = require("time")

local function queue_fixture(catalog_id: string, scheduled_at: string?): string
    local db = assert(database.open())
    local tx = assert(db:begin())
    local request_id = "release-status"
    local job = assert(jobs.enqueue_tx(tx, db:type(), { namespace = "pim", scope = catalog_id, key = request_id,
        owner_locator = { kind = "component", id = catalog_id }, job_type = "kickside.pim.jobs:release_model",
        max_attempts = 1, scheduled_at = scheduled_at, immutable_payload = { catalog_id = catalog_id, request_id = request_id } }))
    assert(tx:execute([[INSERT INTO kickside_pim_release_job (catalog_id, request_id, model_id, version, root, identity, job_id, after_product, done)
        VALUES ($1, $2, 'model', 1, 1, '{}', $3, 'last-on-page', 0)]], { catalog_id, request_id, job.id }))
    assert(tx:commit())
    assert(db:release())
    return job.id :: string
end

local function define()
    test.describe("model release jobs", function()
        test.it("returns one job for the same model version within a batch and across active requests", function()
            local h = scoped.catalog(scoped.member())
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local item = { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } }
            local repeated = { product = item.product, expect_version = item.expect_version }
            local first = assert(h.call("release", { items = { item, item }, idempotency = { namespace = "test", key = "first" } }))
            local job = first.outcomes[1]
            test.not_nil(job.job_id)
            test.eq(first.outcomes[2].job_id, job.job_id, "a batch queues the same model version only once")
            test.eq(first.outcomes[2].request_id, job.request_id)
            test.eq(job_wait.settled(job.job_id, 10).status, "done")

            local function status(value: string)
                local db = assert(database.open())
                local tx = assert(db:begin())
                assert(tx:execute([[UPDATE kickside_job SET status=$1, scheduled_at='2090-01-01T00:00:00Z',
                    lease_until='2090-01-01T00:00:00Z' WHERE id=$2]], { value, job.job_id }))
                assert(tx:execute("UPDATE kickside_pim_release_job SET done = $1 WHERE catalog_id = $2 AND request_id = $3",
                    { value == "done" and 1 or 0, h.id, job.request_id }))
                assert(tx:commit())
                assert(db:release())
            end
            for _, state in ipairs({ "pending", "running" }) do
                status(state)
                local duplicate = assert(h.call("release", { items = { repeated },
                    idempotency = { namespace = "test", key = state } }))
                status("done")
                test.eq(duplicate.outcomes[1].request_id, job.request_id)
                test.eq(duplicate.outcomes[1].job_id, job.job_id)
                test.is_false(duplicate.applied)
            end
            status("dead")
            local later = assert(h.call("release", { items = { item } })).outcomes[1]
            test.not_nil(later.job_id)
            test.is_true(later.job_id ~= job.job_id, "a terminal job leaves the version free to release again")
            test.eq(job_wait.settled(later.job_id, 10).status, "done")
            local replay = assert(h.call("release", { items = { repeated },
                idempotency = { namespace = "test", key = "pending" } }))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].job_id, job.job_id)

            status("running")
            local edit = assert(h.call("apply", { items = { { product = item.product, expect_version = item.expect_version,
                set = { { attr = "core.care", value = "A newer model version" } } } } }))
            local next_version = assert(h.call("release", { items = { { product = item.product, expect_version = edit.outcomes[1].version } } })).outcomes[1]
            status("done")
            test.eq(next_version.outcome, "queued")
            test.is_true(next_version.job_id ~= job.job_id, "versions of the same model have separate active jobs")
            test.eq(job_wait.settled(next_version.job_id, 10).status, "done")
        end)

        test.it("refuses the queued model release when its requester loses WRITE", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local requester, id = fixture.user(h)
            assert(h.call("grant", { subject_id = id, mask = 11 }))
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local topic = "release_scope:" .. h.id
            local resolving = assert(process.listen(topic))
            faults.arm(h.id, "release_scope", nil, { pid = tostring(process.pid()), topic = topic })
            local queued = assert(requester("release", {
                items = { { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } } },
            })).outcomes[1]
            test.eq(queued.outcome, "queued")

            local selected = channel.select({ resolving:case_receive(), time.after("10s"):case_receive() })
            process.unlisten(resolving)
            assert(selected.channel == resolving, "the worker did not reach live scope resolution")
            local grant = assert(h.call("grant", { subject_id = id, mask = 9 }))
            assert(process.send(selected.value, topic, true))
            test.is_true(grant.success)
            local job = job_wait.settled(queued.job_id, 10)
            test.eq(job.status, "dead")
            test.not_nil(tostring(job.last_error):find("Component not found or access denied", 1, true), tostring(job.last_error))
            local _, denied = requester("apply", { items = { { product = { sku = "DENIED" }, create = {} } } })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            local status = assert(requester("get_model_release", { request_id = queued.request_id }))
            test.eq(status.status, "failed")
            test.is_nil(status.after_product)
            test.eq(#assert(h.call("list_publications", { channel = "web" })).items, 0)
        end)

        test.it("reads the Jobs completion through the catalog contract", function()
            local member = scoped.member()
            local h = scoped.catalog(member)
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local request = { items = { { product = { id = model.product_id }, expect_version = model.version } } }
            local job = assert(h.call("release", request)).outcomes[1]
            test.eq(job_wait.settled(job.job_id, 10).status, "done")

            local status, err = h.call("get_model_release", { request_id = job.request_id })
            test.is_nil(err, tostring(err))
            test.eq(status.job_id, job.job_id)
            test.eq(status.status, "done")
        end)

        test.it("replays model job IDs after completed-work retention removes their rows", function()
            local h = scoped.catalog(scoped.member())
            fixture.boot(h)
            local items = {}
            for _, sku in ipairs({ "RDG-moss-40", "RDG-moss", "RDG-slate" }) do
                local product = assert(h.call("get", { product = { sku = sku } })).product
                items[#items + 1] = { product = { id = product.product_id }, expect_version = product.version, channels = { "web" } }
            end
            local request = { items = items, idempotency = { namespace = "test", key = "retained-receipt" } }
            local first = assert(h.call("release", request))
            test.eq(first.outcomes[1].outcome, "released")
            for i = 2, 3 do
                test.eq(first.outcomes[i].outcome, "queued")
                test.eq(job_wait.settled(first.outcomes[i].job_id, 10).status, "done")
            end
            local db = assert(database.open())
            assert(db:execute("UPDATE kickside_pim_release_job SET completed_at='2000-01-01T00:00:00Z' WHERE catalog_id=$1", { h.id }))
            assert(db:release())
            test.is_true(assert(fixture.retain()).success)
            db = assert(database.open())
            local rows = assert(db:query("SELECT request_id FROM kickside_pim_release_job WHERE catalog_id=$1", { h.id }))
            assert(db:release())
            test.eq(#rows, 0)

            local replay, err = h.call("release", request)
            test.is_nil(err, tostring(err))
            test.is_true(replay.replayed)
            test.eq(replay.seq, first.seq)
            for i = 1, 3 do
                test.eq(replay.outcomes[i].outcome, first.outcomes[i].outcome)
                test.eq(replay.outcomes[i].request_id, first.outcomes[i].request_id)
                test.eq(replay.outcomes[i].job_id, first.outcomes[i].job_id)
            end
        end)


        test.it("returns one durable job reference and records model releases as the requesting administrator", function()
            local h = scoped.catalog(scoped.member())
            fixture.boot(h)
            local requester = scoped.member()
            assert(h.call("grant", { subject_id = requester.id, mask = 11 }))
            assert(h.call("apply", { items = { { product = { sku = "RDG-moss-40" }, expect_version = "any", status = "draft" } } }))
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local request = {trace_context={trace_id="model-trace",run_id="model-run",correlation_key="model-correlation"}, items = { { product = { id = model.product_id }, expect_version = model.version } },
                idempotency = { namespace = "test", key = "model-release" } }
            local first, err = requester.call("release", request, h.id)
            test.is_nil(err, tostring(err))
            test.eq(first.outcomes[1].outcome, "queued")
            local job_id = first.outcomes[1].job_id
            test.not_nil(job_id)
            local replay = assert(requester.call("release", request, h.id))
            test.eq(replay.outcomes[1].job_id, job_id)
            test.is_true(replay.replayed)
            local ref = { request_id = first.outcomes[1].request_id }
            local status, status_err = requester.call("get_model_release", ref, h.id)
            assert(status, tostring(status_err))
            test.eq(status.job_id, job_id)
            test.eq(status.request_id, ref.request_id)
            test.eq(status.model_id, model.product_id)
            local elsewhere = scoped.catalog(requester)
            local missing, missing_err = elsewhere.call("get_model_release", ref)
            test.is_nil(missing)
            test.eq(missing_err:kind(), errors.NOT_FOUND)
            local job = job_wait.settled(job_id, 10)
            test.eq(job.status, "done")
            test.eq(job.job_type, "kickside.pim.jobs:release_model")
            test.is_true(assert(h.call("settle", {})).done)
            local releases = 0
            for _, event in ipairs(fixture.events(h)) do
                if event.type == "kickside.pim.events:product.released" then
                    releases = releases + 1
                    test.eq(assert(event.trace_context).trace_id, "model-trace")
                    test.eq(event.trace_context.run_id, "model-run")
                    test.eq(event.trace_context.correlation_key, "model-correlation")
                end
            end
            test.eq(releases, 5)
            test.eq(#assert(h.call("list_publications", { channel = "web" })).items, 5)
            local completed = assert(requester.call("get_model_release", ref, h.id))
            test.eq(completed.status, "done")
            test.not_nil(completed.after_product)
            test.eq(#assert(h.call("list_releases", { product = { sku = "RDG-moss-40" } })).releases, 0)
            local history = assert(h.call("list_history", { limit = 10 }))
            local released = 0
            for _, entry in ipairs(history.entries) do
                if entry.kind == "released" then
                    test.eq(entry.actor, requester.id)
                    released = released + 1
                end
            end
            test.eq(released, 5)
        end)

        test.it("exposes queued page progress and cancellation to catalog readers over HTTP", function()
            local owner, reader = scoped.member(), scoped.member()
            local h = scoped.catalog(owner)
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local job_id = queue_fixture(h.id, "2090-01-01T00:00:00Z")
            local request = { request_id = "release-status" }
            local queued = reader.invoke(h.id, "get_model_release", request)
            test.eq(queued.status, 200)
            test.eq(queued.body.data.job_id, job_id)
            test.eq(queued.body.data.status, "queued")
            test.eq(queued.body.data.after_product, "last-on-page")
            test.is_nil(queued.body.data.identity)
            test.is_true(assert(jobs.cancel(job_id)).canceled)
            test.eq(assert(reader.call("get_model_release", request, h.id)).status, "cancelled")
        end)

        test.it("reports a terminal worker failure through the catalog contract", function()
            local h = fixture.catalog()
            local job_id = queue_fixture(h.id, nil)
            local _, err = jobs.nudge_workers()
            test.is_nil(err, tostring(err))
            test.eq(job_wait.settled(job_id, 10).status, "dead")
            local status = assert(h.call("get_model_release", { request_id = "release-status" }))
            test.eq(status.status, "failed")
            test.eq(status.job_id, job_id)
            test.eq(status.after_product, "last-on-page")
        end)
    end)
end
return { run = test.run_cases(define) }
