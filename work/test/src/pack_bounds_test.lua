-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local scoped = require("scoped")
local fixture = require("fixture")
local identifiers = require("identifiers")
local probe = require("probe")
local registry = require("registry")

local PACK = "app.pack_catalog:kanban_pack"
local NEXT = "app.pack_catalog:kanban_next_pack"

local function install(admin: scoped.Session): string
    local result = assert(admin.call("create", {
        idempotency_key = fixture.fresh_prefix(), pack = PACK, starter = false,
    }))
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
            local _, interrupted = installer.call("pack_apply", request)
            test.eq(assert(interrupted):details().code, "pack_test_interrupted")
            assert(owner.call("revoke", { subject_id = installer.id }, id))
            assert(owner.call("grant", { subject_id = installer.id, mask = 3 }, id))
            local _, denied = installer.call("pack_apply", request)
            test.eq(assert(denied):kind(), errors.PERMISSION_DENIED)
            test.eq(assert(owner.call("get_schema", {}, id)).generation, 1)
        end)

        test.it("preserves a managed view changed while a pack upgrade is held", function()
            local admin = scoped.admin()
            local id = install(admin)
            local view_id = assert(identifiers.resource(id, "view", "all"))
            local request = { board_id = id, pack = NEXT, expected_generation = 1, key = "view-race" }
            paused = id
            probe.set_pause(id, "before_schema")
            local _, interrupted = admin.call("pack_apply", request)
            test.eq(assert(interrupted):details().code, "pack_test_interrupted")
            assert(admin.call("save_view", { view_id = view_id, view = { type = "list", columns = { "note" } } }, id))
            probe.set_pause(id, "ready")
            local _, conflict = admin.call("pack_apply", request)
            test.eq(assert(conflict):kind(), errors.CONFLICT)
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
            test.eq(result.status, "done")
            local automation = assert(identifiers.resource(id, "automation", "stages"))
            local context = assert(admin.call("attachment_context", { id = automation }))
            test.eq(context._portable_input.board_id, target.id)
        end)
    end)
end

return { run = test.run_cases(define) }
