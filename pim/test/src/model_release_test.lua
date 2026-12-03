-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local job_wait = require("job_wait")
local jobs = require("jobs")
local channel = require("channel")
local faults = require("faults")
local process = require("process")
local time = require("time")
local database = require("database")
local maintenance_repo = require("maintenance_repo")
local retention = require("retention")
local funcs = require("funcs")
local uuid = require("uuid")

local function prune_work(h, class, before, limit)
    return assert(database.with_tx("expire release work", function(tx)
        return maintenance_repo.prune_class(tx, h.id, class, retention.at(before), limit)
    end))
end

local function settle_release(h, job_id)
    local result = assert(funcs.call("kickside.pim.jobs:owner", { change = {
        kind = "lease_released", job_id = job_id, owner_locator = { kind = "component", id = h.id },
    } }))
    test.is_true(result.success, tostring(result.error))
end

local function stored_status(h, request_id)
    local db = assert(database.open())
    local rows, err = db:query("SELECT status FROM kickside_pim_release_job WHERE catalog_id = $1 AND request_id = $2",
        { h.id, request_id })
    db:release()
    return assert(assert(rows, tostring(err))[1]).status
end

local function define()
    test.describe("model release jobs", function()
        test.it("returns one job for the same model version within a batch and across active requests", function()
            local h = scoped.catalog(scoped.member())
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local item = { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } }
            local repeated = { product = item.product, expect_version = item.expect_version }
            local topic = "release_scope:" .. h.id
            local resolving = assert(process.listen(topic))
            faults.arm("actor:" .. h.actor:id(), "pause_deferred_settings", nil, { pid = tostring(process.pid()), topic = topic })
            local first = assert(h.call("release", { items = { item, item }, idempotency = { namespace = "test", key = "first" } }))
            local job = first.outcomes[1]
            test.not_nil(job.job_id)
            test.eq(first.outcomes[2].request_id, job.request_id)
            test.eq(first.outcomes[2].job_id, job.job_id)
            local selected = channel.select({ resolving:case_receive(), time.after("10s"):case_receive() })
            process.unlisten(resolving)
            assert(selected.channel == resolving, "release did not reach deferred settings")

            local duplicate = assert(h.call("release", { items = { repeated },
                idempotency = { namespace = "test", key = "running" } }))
            test.eq(duplicate.outcomes[1].request_id, job.request_id)
            test.eq(duplicate.outcomes[1].job_id, job.job_id)
            test.is_false(duplicate.applied)

            local edit = assert(h.call("apply", { items = { { product = item.product, expect_version = item.expect_version,
                set = { { attr = "core.care", value = "A newer model version" } } } } }))
            local next_version = assert(h.call("release", { items = { { product = item.product, expect_version = edit.outcomes[1].version } } })).outcomes[1]
            assert(process.send(selected.value, topic, true))
            test.eq(next_version.outcome, "queued")
            test.is_true(next_version.job_id ~= job.job_id, "versions of the same model have separate active jobs")
            test.eq(job_wait.settled(job.job_id, 10).status, "done")
            test.eq(job_wait.settled(next_version.job_id, 10).status, "done")

            local replay = assert(h.call("release", { items = { repeated },
                idempotency = { namespace = "test", key = "running" } }))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].job_id, job.job_id)
            local later = assert(h.call("release", { items = {
                { product = item.product, expect_version = edit.outcomes[1].version },
            } })).outcomes[1]
            test.eq(later.outcome, "queued")
            test.is_true(later.job_id ~= next_version.job_id, "a terminal job leaves the version free to release again")
            test.eq(job_wait.settled(later.job_id, 10).status, "done")
        end)

        test.it("refuses the queued model release when its requester loses WRITE", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local requester, id = fixture.user(h)
            assert(h.call("grant", { subject_id = id, mask = 11 }))
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            faults.arm(h.id, "pause_projection_on_release")
            local queued, append_err = requester("release", {
                items = { { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } } },
            })
            test.is_nil(queued)
            test.not_nil(append_err)
            local events = fixture.events(h)
            local request = events[#events]
            test.eq(request.type, "kickside.pim.events:model.release_requested")
            local grant = assert(h.call("grant", { subject_id = id, mask = 9 }))
            local projection = { kind = "kickside.pim:catalog_model" }
            test.eq(assert(h.call("resume_plugin_projection", projection)).status, "active")
            test.is_true(assert(h.call("settle", {})).done)
            local stored = assert(h.call("get_model_release", { request_id = request.body.request_id }))
            test.is_true(grant.success)
            local job = job_wait.settled(stored.job_id, 10)
            test.eq(job.status, "dead")
            test.not_nil(tostring(job.last_error):find("Component not found or access denied", 1, true), tostring(job.last_error))
            local _, denied = requester("apply", { items = { { product = { sku = "DENIED" }, create = {} } } })
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            settle_release(h, stored.job_id)
            local status = assert(requester("get_model_release", { request_id = request.body.request_id }))
            test.eq(status.status, "failed")
            test.is_nil(status.after_product)
            test.eq(#assert(h.call("list_publications", { channel = "web" })).items, 0)
        end)

        test.it("fails the conflicted model release attempt and completes on the Jobs retry", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            faults.arm(h.id, "release_conflict")
            local queued = assert(h.call("release", { items = {
                { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } },
            } })).outcomes[1]
            local job = job_wait.settled(assert(queued.job_id), 30)
            test.eq(job.status, "done")
            test.eq(job.execution_seq, 2, "Jobs runs a second attempt after the conflicted append")
            test.eq(assert(h.call("get_model_release", { request_id = queued.request_id })).status, "done")
            test.is_true(#assert(h.call("list_publications", { channel = "web" })).items > 0)
        end)

        test.it("stores terminal worker failure and expires unsuccessful release work by creation age", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            faults.arm(h.id, "release_failed")
            local queued = assert(h.call("release", { items = {
                { product = { id = model.product_id }, expect_version = model.version, channels = { "web" } },
            } })).outcomes[1]
            local failed = job_wait.settled(assert(queued.job_id), 10)
            test.eq(failed.status, "dead")
            test.not_nil(tostring(failed.last_error):find("fixture refused kickside.pim.events:product.released", 1, true))
            settle_release(h, queued.job_id)
            test.eq(stored_status(h, queued.request_id), "failed")
            local status = assert(h.call("get_model_release", { request_id = queued.request_id }))
            test.eq(status.status, "failed")
            test.eq(status.job_id, queued.job_id)
            test.is_nil(status.after_product)
            test.eq(#assert(h.call("list_publications", { channel = "web" })).items, 0)
            local now = time.now():unix()
            test.eq(prune_work(h, "release_job", now + retention.DAY, 10).removed, 0)
            test.eq(prune_work(h, "release_abandoned", now - retention.DAY, 10).removed, 0)
            test.eq(prune_work(h, "release_abandoned", now + retention.DAY, 10).removed, 1)
            local missing, err = h.call("get_model_release", { request_id = queued.request_id })
            test.is_nil(missing)
            test.eq(assert(err):details().code, "model_release_absent")
        end)

        test.it("settles a release with a missing Jobs row as a persistent failure", function()
            local h = fixture.catalog()
            fixture.boot(h)
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local request_id, missing_job = uuid.v4(), uuid.v4()
            local db = assert(database.open())
            local _, insert_err = db:execute([[INSERT INTO kickside_pim_release_job
                (catalog_id, request_id, model_id, version, root, identity, job_id, after_product, status, created_at)
                VALUES ($1, $2, $3, $4, 1, '{}', $5, '', 'queued', $6)]],
                { h.id, request_id, model.product_id, model.version, missing_job, retention.at(time.now():unix()) })
            db:release()
            test.is_nil(insert_err)
            settle_release(h, missing_job)
            settle_release(h, missing_job)
            test.eq(stored_status(h, request_id), "failed")
            local status = assert(h.call("get_model_release", { request_id = request_id }))
            test.eq(status.status, "failed")
            test.eq(status.job_id, missing_job)
            test.is_nil(status.after_product)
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

        test.it("replays model job IDs after completed-work retention deletes the bounded pages", function()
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
            local now = time.now():unix()
            test.eq(prune_work(h, "release_abandoned", now + retention.DAY, 10).removed, 0)
            test.eq(prune_work(h, "release_job", now - retention.DAY, 10).removed, 0)
            local page = prune_work(h, "release_job", now + retention.DAY, 1)
            test.eq(page.removed, 1)
            test.is_true(page.more)
            test.eq(prune_work(h, "release_job", now + retention.DAY, 10).removed, 1)
            for i = 2, 3 do
                local status, err = h.call("get_model_release", { request_id = first.outcomes[i].request_id })
                test.is_nil(status)
                test.eq(assert(err):details().code, "model_release_absent")
            end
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

        test.it("exposes active release and cancellation to catalog readers over HTTP", function()
            local owner, reader = scoped.member(), scoped.member()
            local h = scoped.catalog(owner)
            fixture.boot(h)
            assert(h.call("grant", { subject_id = reader.id, mask = 1 }))
            local model = assert(h.call("get", { product = { sku = "RDG" } })).product
            local topic = "release_scope:" .. h.id
            local resolving = assert(process.listen(topic))
            faults.arm("actor:" .. owner.id, "pause_deferred_settings", nil, { pid = tostring(process.pid()), topic = topic })
            local result = assert(h.call("release", { items = {
                { product = { id = model.product_id }, expect_version = model.version },
            } })).outcomes[1]
            local selected = channel.select({ resolving:case_receive(), time.after("10s"):case_receive() })
            process.unlisten(resolving)
            assert(selected.channel == resolving, "release did not reach deferred settings")
            local request = { request_id = result.request_id }
            local active = reader.invoke(h.id, "get_model_release", request)
            local cancelled, cancel_err = jobs.cancel(result.job_id)
            assert(process.send(selected.value, topic, true))
            test.eq(active.status, 200)
            test.eq(active.body.data.job_id, result.job_id)
            test.eq(active.body.data.status, "running")
            test.is_nil(active.body.data.identity)
            test.is_true(assert(cancelled, tostring(cancel_err)).canceled)
            test.eq(job_wait.settled(result.job_id, 10).status, "cancelled")
            settle_release(h, result.job_id)
            test.eq(stored_status(h, result.request_id), "cancelled")
            local terminal = reader.invoke(h.id, "get_model_release", request)
            test.eq(terminal.status, 200)
            test.eq(terminal.body.data.status, "cancelled")
        end)
    end)
end
return { run = test.run_cases(define) }
