-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local registry = require("registry")
local sql = require("sql")
local api_fixtures = require("api_fixtures")
local delivery_wait = require("delivery_wait")
local library_fixtures = require("library_fixtures")
local notify = require("mail_notify")
local notifier = require("notifier")
local jobs = require("jobs")
local outbox = require("outbox")
local message_repo = require("message_repo")

local PART = "realtime-failed-broadcast"
local FAULT = "fixture.refuse_library"

return {run = test.run_cases(function()
    test.describe("Mail realtime", function()
        test.after_each(function()
            local db = assert(sql.get("app:db"))
            assert(db:execute("DELETE FROM mail_realtime_fixture WHERE topic=$1 AND subject=$2", {FAULT, PART}))
            assert(db:release())
            library_fixtures.remove({{kind = "part", name = PART}})
        end)

        test.it("commits the library write when the realtime binding refuses the broadcast", function()
            local binding = assert(registry.get("app.mail_realtime:realtime_binding"))
            test.is_true(binding.data.contracts[1].default)
            test.is_nil((registry.get("kickside.realtime:realtime_binding")))
            local editor = api_fixtures.session("editor_sender")
            local executor = assert(funcs.new():with_actor(editor.actor):with_scope(editor.scope))
            local part = {kind = "part", name = PART, title = "Realtime fixture", description = "",
                html = "<p>Fixture</p>", text = "Fixture", schema = {type = "object", properties = {}}, samples = {}}
            local preview = assert(executor:call("kickside.mail.traits:library_preview", {message = "notice", create = part}))
            part.preview_id = assert(preview.preview_id, preview.error)

            local db = assert(sql.get("app:db"))
            assert(db:execute("INSERT INTO mail_realtime_fixture (topic,subject,data,observed) VALUES ($1,$2,$3,$4)",
                {FAULT, PART, "{}", "uncalled"}))
            assert(db:release())
            local wait_for_refusal = delivery_wait.observe("library_refused", "8s")
            local receipt = assert(executor:call("kickside.mail.traits:library_create", part))
            local observed = wait_for_refusal(function()
                local db = assert(sql.get("app:db"))
                local rows = assert(db:query("SELECT observed FROM mail_realtime_fixture WHERE topic=$1 AND subject=$2",
                    {FAULT, PART}))
                assert(db:release())
                return rows[1].observed
            end, function(value) return value ~= "uncalled" end)
            library_fixtures.await_live(assert(receipt.seq))
            local saved = assert(library_fixtures.call(executor, "get", {kind = part.kind, name = PART}))
            test.eq(PART, saved.name)
            test.is_true(saved.revision > 0)

            library_fixtures.await_sync_idle()
            test.eq("done", assert(library_fixtures.sync_job(saved.seq)).status)
            test.eq(tostring(saved.revision), observed)
        end)

        test.it("returns the native errors from retention notices and job wakes", function()
            local notice, nudge = notifier.notify, jobs.nudge_workers
            local notice_error = errors.new({kind = errors.UNAVAILABLE, retryable = true, message = "Retention unavailable"})
            local wake_error = errors.new({kind = errors.TIMEOUT, retryable = true, message = "Job wake timed out"})
            notifier.notify = function() return nil, notice_error end
            jobs.nudge_workers = function() return nil, wake_error end
            local retention_err, wake_err = notify.retention(), notify.nudge()
            notifier.notify, jobs.nudge_workers = notice, nudge
            test.eq(errors.UNAVAILABLE, assert(retention_err):kind())
            test.eq("Retention unavailable", retention_err:message())
            test.is_true(retention_err:retryable())
            test.eq(errors.TIMEOUT, assert(wake_err):kind())
            test.eq("Job wake timed out", wake_err:message())
            test.is_true(wake_err:retryable())
        end)

        test.it("returns the committed settlement with its activity notification error", function()
            local complete, finish, activity = jobs.complete_tx, message_repo.finish, notify.activity
            local expected = {run_history_settled = true}
            local fault = errors.new({kind = errors.UNAVAILABLE, retryable = true, message = "Activity unavailable"})
            jobs.complete_tx = function() return expected, nil end
            message_repo.finish = function() return true, nil end
            notify.activity = function() return fault end
            local refusal = errors.new({kind = errors.INVALID, retryable = false, message = "Provider refused mail"})
            local completion, err = outbox.settle({id = "fixture-message", job_id = "fixture-job", attempts = 1,
                subject = "Fixture settlement"}, {token = "fixture-lease", execution_seq = 1}, nil, refusal, false)
            jobs.complete_tx, message_repo.finish, notify.activity = complete, finish, activity

            test.eq(expected, completion)
            test.eq(errors.UNAVAILABLE, assert(err):kind())
            local details = err:details()
            test.eq("mail_notification_failed", details.code)
            test.is_true(details.committed)
            test.eq("fixture-message", details.message_id)
            test.is_true(details.cause.retryable)
        end)
    end)
end)}
