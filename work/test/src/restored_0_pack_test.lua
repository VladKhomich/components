-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local fixture = require("fixture")
local identifiers = require("identifiers")
local probe = require("probe")
local registry = require("registry")
local steps = require("steps")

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
            local id = assert(admin.call("create", {
                idempotency_key = fixture.fresh_prefix(), pack = PACK, starter = false,
            })).board_id :: string
            local reviewed, edited = scoped.board(admin), scoped.board(admin)
            original = assert(registry.get(NEXT))
            local revised = assert(registry.get(NEXT))
            revised.data.automations[1].input.board_id = reviewed.id
            update(revised)
            local automation = assert(identifiers.resource(id, "automation", "stages"))
            local request = { board_id = id, pack = NEXT, expected_generation = 1, key = "stale-automation" }
            paused = id
            probe.set_pause(id, "before_schema")
            local _, interrupted = admin.call("pack_apply", request)
            test.eq(assert(interrupted):details().code, "pack_test_interrupted")
            assert(admin.call("automation_reconfigure", { id = automation, input = { board_id = edited.id } }))
            local before = assert(admin.call("view_revision", { view_id = automation }))
            probe.set_pause(id, "ready")
            local _, conflict = admin.call("pack_apply", request)
            test.eq(assert(conflict):kind(), errors.CONFLICT, tostring(conflict))
            test.is_false(conflict:retryable())
            steps.wait_for_job(steps.board_job(id, "kickside.work.jobs:pack"), function(job): boolean
                return job.status == "pending" and job.scheduled_at == nil and type(job.last_error) == "string"
                    and job.last_error:find("context subject version mismatch", 1, true) ~= nil
            end)
            local artifact = assert(admin.call("automation_artifact", { id = automation }))
            test.eq(artifact.spec.input.board_id, edited.id)
            test.eq(assert(admin.call("view_revision", { view_id = automation })), before)
        end)
    end)
end

return { run = test.run_cases(define) }
