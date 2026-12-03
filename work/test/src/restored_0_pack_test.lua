-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local fixture = require("fixture")
local identifiers = require("identifiers")
local probe = require("probe")
local steps = require("steps")
local registry = require("registry")

local PACK = "app.pack_catalog:kanban_pack"
local NEXT = "app.pack_catalog:kanban_next_pack"

local function update(entry: registry.Entry)
    local changes = assert(registry.snapshot()):changes()
    changes:update(entry)
    assert(changes:apply())
end

local function define()
    test.describe("pack reviewed automation revision", function()
        local original: registry.Entry?
        local paused: string?
        test.after_each(function()
            if original then update(original); original = nil end
            if paused then probe.set_pause(paused, "ready"); paused = nil end
        end)

        test.it("conflicts without changing an automation after its reviewed revision is stale", function()
            local admin = scoped.admin()
            local created = assert(admin.call("create", {
                idempotency_key = fixture.fresh_prefix(), pack = PACK, starter = false,
            }))
            steps.pack_done(created.job_id)
            local id = created.board_id :: string
            local reviewed, edited = scoped.board(admin), scoped.board(admin)
            original = assert(registry.get(NEXT))
            local revised = assert(registry.get(NEXT))
            revised.data.automations[1].input.board_id = reviewed.id
            update(revised)
            local automation = assert(identifiers.resource(id, "automation", "stages"))
            local request = { board_id = id, pack = NEXT, expected_generation = 1, key = "stale-automation" }
            paused = id
            probe.set_pause(id, "before_schema")
            local started = assert(admin.call("pack_apply", request))
            steps.wait_for_job(started.job_id, function(job): boolean return job.last_error ~= nil end)
            local locator = { operation_id = started.operation_id }
            test.eq(assert(admin.call("move_status", locator, id)).error_code, "pack_test_interrupted")
            assert(admin.call("automation_reconfigure", { id = automation, input = { board_id = edited.id } }))
            local before = assert(admin.call("view_revision", { view_id = automation }))
            probe.set_pause(id, "ready")
            steps.wait_for_job(started.job_id, function(job): boolean
                return type(job.last_error) == "string" and job.last_error:find("context subject version mismatch", 1, true) ~= nil
            end)
            local conflict = assert(admin.call("move_status", locator, id))
            test.eq(conflict.status, "failed")
            test.eq(conflict.error_code, "version_mismatch")
            local artifact = assert(admin.call("automation_artifact", { id = automation }))
            test.eq(artifact.spec.input.board_id, edited.id)
            test.eq(assert(admin.call("view_revision", { view_id = automation })), before)
        end)
    end)
end

return { run = test.run_cases(define) }
