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

local function install(admin: scoped.Session): string
    local result = assert(admin.call("create", {
        idempotency_key = fixture.fresh_prefix(), pack = PACK, starter = false,
    }))
    steps.pack_done(result.job_id)
    return result.board_id :: string
end

local function update(entry: registry.Entry)
    local changes = assert(registry.snapshot()):changes()
    changes:update(entry)
    assert(changes:apply())
end

local function define()
    test.describe("pack execution bounds", function()
        local original: registry.Entry?
        local paused: string?
        test.after_each(function()
            if original then update(original); original = nil end
            if paused then probe.set_pause(paused, "ready"); paused = nil end
        end)

        test.it("requires the installer to retain ADMIN when replaying a pack", function()
            local owner, installer = scoped.admin(), scoped.admin()
            local id = install(owner)
            assert(owner.call("grant", { subject_id = installer.id, mask = 15 }, id))
            local request = { board_id = id, pack = NEXT, expected_generation = 1, key = "revoked" }
            paused = id
            probe.set_pause(id, "before_schema")
            local started = assert(installer.call("pack_apply", request))
            steps.wait_for_job(started.job_id, function(job): boolean return job.last_error ~= nil end)
            local locator = { operation_id = started.operation_id }
            test.eq(assert(installer.call("move_status", locator, id)).error_code, "pack_test_interrupted")
            assert(owner.call("revoke", { subject_id = installer.id }, id))
            assert(owner.call("grant", { subject_id = installer.id, mask = 3 }, id))
            local _, denied = installer.call("pack_apply", request)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            probe.set_pause(id, "ready")
            steps.wait_for_slot(started.job_id)
            test.eq(assert(owner.call("move_status", locator, id)).status, "failed")
            test.eq(assert(owner.call("get_schema", {}, id)).generation, 1)
        end)

        test.it("preserves a managed view changed while a pack upgrade is held", function()
            local admin = scoped.admin()
            local id = install(admin)
            local view_id = assert(identifiers.resource(id, "view", "all"))
            local request = { board_id = id, pack = NEXT, expected_generation = 1, key = "view-race" }
            paused = id
            probe.set_pause(id, "before_schema")
            local started = assert(admin.call("pack_apply", request))
            steps.wait_for_job(started.job_id, function(job): boolean return job.last_error ~= nil end)
            local locator = { operation_id = started.operation_id }
            test.eq(assert(admin.call("move_status", locator, id)).error_code, "pack_test_interrupted")
            assert(admin.call("save_view", { view_id = view_id, view = { type = "list", columns = { "note" } } }, id))
            probe.set_pause(id, "ready")
            steps.wait_for_job(started.job_id, function(job): boolean
                return type(job.last_error) == "string" and job.last_error:find("context subject version mismatch", 1, true) ~= nil
            end)
            local conflict = assert(admin.call("move_status", locator, id))
            test.eq(conflict.status, "failed")
            test.eq(conflict.error_code, "version_mismatch")
            test.eq(assert(admin.call("get_view", { view_id = view_id }, id)).view.columns[1], "note")
        end)

        test.it("reconfigures the managed automation through an installed pack upgrade", function()
            local admin = scoped.admin()
            local id = install(admin)
            local target = scoped.board(admin)
            original = assert(registry.get(NEXT))
            local revised = assert(registry.get(NEXT))
            revised.data.automations[1].input.board_id = target.id
            update(revised)
            local result = assert(admin.call("pack_apply", {
                board_id = id, pack = NEXT, expected_generation = 1, key = "automation-upgrade",
            }))
            steps.pack_done(result.job_id)
            test.eq(assert(admin.call("move_status", { operation_id = result.operation_id }, id)).status, "done")
            local automation = assert(identifiers.resource(id, "automation", "stages"))
            local artifact = assert(admin.call("automation_artifact", { id = automation }))
            test.eq(artifact.spec.input.board_id, target.id)
        end)
    end)
end

return { run = test.run_cases(define) }
