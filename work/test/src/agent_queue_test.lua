-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local registry = require("registry")
local scoped = require("scoped")
local steps = require("steps")
local time = require("time")

local PACK = "kickside.work.agent_queue:pack"
local PROVIDER = "kickside.work.agent_queue:plugin"
local ADMISSION = "kickside.work.agent_queue.security:work_plugin"

local function expiry(duration: string): string
    return time.now():add(assert(time.parse_duration(duration))):utc():format("2006-01-02T15:04:05.000000000Z")
end

local function queue(admin: scoped.Session): fixture.Handle
    return scoped.board(admin, { key_prefix = fixture.fresh_prefix() }, PACK)
end

local function listed(session: scoped.Session): steps.Map?
    for _, pack in ipairs(assert(session.call("list_packs", {})).packs) do
        if pack.id == PACK then return pack :: steps.Map end
    end
    return nil
end

local function define()
    test.describe("Agent Queue pack", function()
        local removed: { registry.Entry } = {}

        test.after_each(function()
            if #removed > 0 then
                local changes = assert(registry.snapshot()):changes()
                for _, entry in ipairs(removed) do changes:create(entry) end
                assert(changes:apply())
                removed = {}
            end
        end)

        test.it("lists and applies the pack only while its provider is admitted", function()
            local admin = scoped.admin()
            local pack = assert(listed(scoped.member()), "Agent Queue is missing from the pack catalog")
            test.eq(pack.title, "Agent Queue")
            local board = fixture.board({ bare = true })
            steps.call(board, "grant", { subject_id = admin.id, mask = 15 })
            local request = { board_id = board.id, pack = PACK, version = pack.version, expected_generation = 1, key = "queue" }
            local started = assert(admin.call("pack_apply", request))
            steps.pack_done(started.job_id)
            test.eq(assert(admin.call("move_status", { operation_id = started.operation_id }, board.id)).status, "done")
            local schema = assert(admin.call("get_schema", {}, board.id))
            test.eq(schema.pack.id, PACK)
            test.eq(schema.outdated, false)
            local item = steps.create(board, "task", { title = "Run job" })
            test.eq(assert(steps.get(board, item)).item.state, "queued")

            local policy = assert(registry.get(ADMISSION))
            local changes = assert(registry.snapshot()):changes()
            changes:delete(ADMISSION)
            assert(changes:apply())
            removed[#removed + 1] = policy

            test.is_nil(listed(admin))
            test.eq(assert(admin.call("get_schema", {}, board.id)).outdated, true)
            local fleet = assert(admin.call("contract_request", { contract = "kickside.work:packs", method = "list", value = { pack = PACK } }))
            test.eq(fleet.boards[1].board_id, board.id)
            test.eq(fleet.boards[1].outdated, true)
            request.expected_generation = schema.generation
            request.key = "revoked"
            for _, method in ipairs({ "pack_plan", "pack_apply" }) do
                local result, err = admin.call(method, request)
                test.is_nil(result)
                test.eq(assert(err):details().code, "pack_unavailable")
            end

            local binding = assert(registry.get(PROVIDER))
            local uninstall = assert(registry.snapshot()):changes()
            uninstall:delete(PROVIDER)
            assert(uninstall:apply())
            removed[#removed + 1] = binding
            test.is_nil(listed(admin))
            test.eq(assert(admin.call("get_schema", {}, board.id)).outdated, true)
            test.eq(assert(steps.get(board, item)).item.state, "queued")
        end)

        test.it("owns the lease fields through claim and renew", function()
            local admin = scoped.admin()
            local h = queue(admin)
            local claimant = { kind = "user", id = admin.id }
            local item = steps.create(h, "task", { title = "Run job" })
            local past = "2000-01-01T00:00:00Z"
            local missed = steps.one(h, { op = "transition", item = item, transition = "claim",
                values = { claimant = claimant, claim_expires_at = past } })
            test.eq(missed.findings and missed.findings[1].code, "timer_deadline_not_future")
            local initial = expiry("5m")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "claim",
                values = { claimant = claimant, claim_expires_at = initial } }).status, "applied")
            local claimed = assert(steps.get(h, item)).item
            for _, op in ipairs({
                { op = "set", item = item, values = { claim_expires_at = expiry("1m") } },
                { op = "set", item = item, values = { claimant = { kind = "user", id = scoped.member().id } } },
                { op = "set", item = item, clear = { "claim_expires_at" } },
            }) do
                local refused = steps.one(h, op)
                test.eq(refused.findings[1].code, "transition_field_required")
            end
            test.eq(steps.one(h, { op = "set", item = item, values = { title = "Changed" } }).status, "applied")
            local missed_renewal = steps.one(h, { op = "transition", item = item, transition = "renew",
                values = { claim_expires_at = past } })
            test.eq(missed_renewal.findings[1].code, "timer_deadline_not_future")
            local extended = expiry("10m")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "renew",
                values = { claim_expires_at = extended } }).status, "applied")
            local stale = steps.one(h, { op = "timer", item = item, state = "claimed", timer = "claim_expiry",
                visit = claimed.visit, scheduled_at = initial })
            test.eq(stale.status, "unchanged")
            local renewed = assert(steps.get(h, item)).item
            test.is_true(renewed.visit > claimed.visit)
            test.eq(renewed.values.claim_expires_at, extended)
            test.eq(renewed.values.claimant.id, admin.id)
            local early = steps.one(h, { op = "timer", item = item, state = "claimed", timer = "claim_expiry",
                visit = renewed.visit, scheduled_at = extended })
            test.eq(early.findings[1].code, "timer_not_due")
        end)

        test.it("admits one concurrent claimant and fences the previous winner after reclaim", function()
            local h = queue(scoped.admin())
            local item = steps.create(h, "task", { title = "Run job" })
            local version = steps.version(h, item)
            local workers = { scoped.member(), scoped.member() }
            for _, worker in ipairs(workers) do
                assert(h.call("grant", { subject_id = worker.id, mask = 3 }))
            end
            local commands = {}
            local expires_at = expiry("5m")
            for i, worker in ipairs(workers) do
                commands[i] = assert(worker.async_call("apply", { key = "claim-" .. i, ops = {
                    { op = "transition", item = item, transition = "claim", expect_version = version,
                        values = { claimant = { kind = "user", id = worker.id }, claim_expires_at = expires_at } },
                } }, h.id))
            end
            local winner, loser
            for i, command in ipairs(commands) do
                assert(command:response():receive())
                local outcome = assert(command:result()):data().outcomes[1]
                if outcome.status == "applied" then
                    winner = workers[i]
                else
                    test.eq(outcome.status, "conflict")
                    test.eq(outcome.findings[1].code, "version_mismatch")
                    loser = workers[i]
                end
            end
            assert(winner and loser, "expected one applied claim and one conflict")
            local claimed = assert(steps.get(h, item)).item
            test.eq(claimed.state, "claimed")
            test.eq(claimed.values.claimant.id, winner.id)

            local released = steps.one(h, { op = "transition", item = item, transition = "release",
                expect_version = claimed.version })
            test.eq(released.status, "applied")
            local reclaimed = assert(loser.call("apply", { key = "reclaim", ops = {
                { op = "transition", item = item, expect_version = released.version, transition = "claim",
                    values = { claimant = { kind = "user", id = loser.id }, claim_expires_at = expires_at } },
            } }, h.id)).outcomes[1]
            test.eq(reclaimed.status, "applied")
            local stale = assert(winner.call("apply", { key = "stale-complete", ops = {
                { op = "transition", item = item, expect_version = claimed.version, transition = "complete" },
            } }, h.id)).outcomes[1]
            test.eq(stale.status, "conflict")
            test.eq(stale.findings[1].code, "version_mismatch")
            test.eq(assert(steps.get(h, item)).item.values.claimant.id, loser.id)
        end)

        test.it("releases a crashed claim when the scheduler fires", function()
            local admin = scoped.admin()
            local h = queue(admin)
            local item = steps.create(h, "task", { title = "Run job" })
            local expires_at = expiry("3s")
            test.eq(steps.one(h, { op = "transition", item = item, transition = "claim",
                values = { claimant = { kind = "user", id = admin.id }, claim_expires_at = expires_at } }).status, "applied")
            local function read() return assert(steps.get(h, item)).item end
            local visit = read().visit
            steps.wait_for("crashed claim to expire", function() return read().state == "queued" end)
            local released = read()
            test.is_nil(released.values.claimant)
            test.is_nil(released.values.claim_expires_at)
            local expirations = {}
            for _, event in ipairs(steps.events(h)) do
                if event.type == "kickside.work.events:timer.fired" then
                    expirations[#expirations + 1] = event.body
                end
            end
            test.eq(#expirations, 1)
            test.eq(expirations[1].visit, visit)
            test.eq(expirations[1].scheduled_at, expires_at)
        end)
    end)
end
return { run = test.run_cases(define) }
