-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local contract = require("contract")
local fs = require("fs")
local funcs = require("funcs")
local registry = require("registry")
local security = require("security")
local sql = require("sql")
local time = require("time")
local test = require("test")
local fixtures = require("fixtures")
local lookup = require("lookup")
local api_fixtures = require("api_fixtures")
local component = require("component")
local jobs = require("jobs")
local jet = require("jet")

local KIND = "kickside.mail.binding:library"

local function open(contract_id, component_id)
    local definition = assert(contract.get(contract_id))
    return assert(definition:open(KIND, {component_id = component_id}))
end

local function rows(statement, args)
    local db = assert(sql.get("app:db"))
    local result, err = db:query(statement, args or {})
    assert(db:release())
    return assert(result, tostring(err))
end

return {run = test.run_cases(function()
    test.describe("Mail library teardown", function()
        local lifecycle, lifecycle_scope
        test.before_all(function()
            lifecycle = assert(security.new_actor("system:lifecycle", {system = true, groups = {"system", "lifecycle"}}))
            lifecycle_scope = assert(security.named_scope("wippy.security:process"))
        end)

        test.it("describes the library through its component status binding", function()
            local declaration = assert(registry.get(KIND))
            test.eq("kickside.mail.binding:status", declaration.data.contracts[1].methods.get_status)
            local status = assert(open("kickside.contract:component", fixtures.library_component_id()):get_status({}))
            test.is_true(status.description:find("Mail library", 1, true) ~= nil)
        end)

        test.it("clears library state twice and leaves uploaded bytes for retention", function()
            local component_id = fixtures.library_component_id()
            local teardown = open("kickside.contract:deletable", component_id)
            local who = api_fixtures.session("upload_editor")
            local storage = assert(fs.get("app:uploads"))
            local gif = "GIF89a\1\0\1\0\128\0\0\0\0\0\255\255\255!\249\4\1\0\0\0\0,\0\0\0\0\1\0\1\0\0\2\2D\1\0;"
            local editor = assert(funcs.new():with_actor(who.actor):with_scope(who.scope))
            local source = assert(lookup.store(who.actor, "image/gif", gif))
            local image = assert(fixtures.call(editor, "add_asset", {kind = "asset", name = "teardown-image", upload_id = source}))
            local upload = assert(lookup.get(image.asset.upload_id))
            local message = {kind = "message", name = "teardown-message", title = "Teardown", description = "",
                subject = "Teardown", base = "plain", html = "{{ block body() }}Mail{{ end }}",
                text = "{{ block body() }}Mail{{ end }}", schema = {type = "object", properties = {}}, samples = {}}
            local preview = assert(fixtures.call(editor, "preview", {message = message.name, create = message}))
            message.preview_id = assert(preview.preview_id)
            local saved = assert(fixtures.call(editor, "create", message))
            fixtures.await_live(saved.seq)
            fixtures.await_sync_idle()
            local original_due = assert(rows("SELECT due_at FROM kickside_mail_asset_file WHERE upload_id=$1", {upload.uuid})[1]).due_at
            local expected_due
            for _ = 1, 2 do
                local started = time.now():unix_nano() // 1000000
                test.is_true(assert(teardown:delete({})).success)
                local finished = time.now():unix_nano() // 1000000
                for _, name in ipairs({"kickside_mail_library", "kickside_mail_library_asset", "kickside_mail_library_history", "kickside_mail_library_reference",
                    "kickside_mail_library_preview", "kickside_mail_library_live", "kickside_mail_library_upload_ref"}) do
                    test.eq(0, #rows("SELECT 1 FROM " .. name .. " LIMIT 1"), name)
                end
                test.eq(0, #assert(assert(registry.overlay(jet.owner)):entries()), "Live overlay entries after teardown")
                local ledger = rows("SELECT due_at FROM kickside_mail_asset_file WHERE upload_id=$1", {upload.uuid})
                local due = assert(ledger[1]).due_at
                if expected_due then
                    test.eq(expected_due, due)
                else
                    test.is_true(due >= math.min(original_due or started, started))
                    test.is_true(due <= math.min(original_due or finished, finished))
                end
                expected_due = due
            end
            test.is_true(storage:exists(upload.storage_path), "The bytes await retention")
            local definition = assert(contract.get("kickside.component:component_service"))
            local owner = assert(definition:with_actor(lifecycle):with_scope(lifecycle_scope):open())
            local deletion = assert(owner:delete({component_id = component_id}))
            test.is_true(deletion.success, tostring(deletion.error))
            test.is_true(deletion.cleanup_pending)
            local job_id = assert(deletion.job_id)
            fixtures.await(function()
                local job, err = jobs.get_job(job_id)
                assert(not err, tostring(err))
                if not job then return false end
                assert(job.status ~= "dead" and job.status ~= "cancelled", tostring(job.last_error))
                return job.status == "done"
            end, "Component deletion job did not complete")
            local threads = assert(assert(contract.get("kickside.core:threads")):open())
            fixtures.await(function()
                local step = assert(funcs.call("kickside.component:retention",
                    {change = {owner_locator = {kind = "component", id = component_id}}}))
                assert(step.success, tostring(step.error))
                if step.needs_continue then return false end
                local components = assert(component.list_system({component_ids = {component_id}}))
                if #components ~= 0 then return false end
                local boundary, err = threads:prune_boundary({thread_id = component_id})
                if err then assert(errors.is(err, errors.NOT_FOUND), tostring(err)) end
                return boundary == nil and err ~= nil
            end, "Component deletion did not purge the library and its thread")
            local swept = assert(funcs.call(fixtures.retention_id(), {}))
            test.is_true(swept.success, tostring(swept.error))
            test.is_false(storage:exists(upload.storage_path), "Mail retention reaps the bytes")
            test.eq(0, #rows("SELECT 1 FROM kickside_mail_asset_file WHERE upload_id=$1", {upload.uuid}), "Asset ledger after reaping")
            test.eq(0, #rows("SELECT 1 FROM kickside_mail_library_live"), "Live marker after reaping")
            lookup.cleanup(who.actor)
        end)
    end)
end)}
