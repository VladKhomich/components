-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local funcs = require("funcs")
local security = require("security")
local scoped = require("scoped")
local steps = require("steps")
local uuid = require("uuid")

local activate, publish = steps.activate, steps.publish
local instantiate, deliver = steps.instantiate, steps.deliver

local function fail_apply(session: scoped.Session, target: string, input: unknown): (unknown, error?)
    local caller = assert(security.policy("app:caller_only"))
    return funcs.new():with_actor(session.actor):with_scope(session.scope:with(caller)):call(target, input)
end

local function code(err: error?, expected: string)
    test.not_nil(err)
    test.eq((err :: error):details().code, expected)
end

return { run = test.run_cases(function()
    test.describe("Work Templates apply failures", function()
        test.it("creates one item on immediate retry after a transient Work apply failure", function()
            local session = scoped.admin()
            local h = scoped.board(session)
            activate(h)
            local template = publish(h, "Retryable preset")
            local key = "transient-apply"
            local failed, err = fail_apply(session, "app:fail_template_instantiate", { value = {
                board_id = h.id, template_id = "weekly", version = template.version, key = key } })
            test.is_nil(failed)
            code(err, "work_apply_unavailable")
            test.is_true(assert(err):retryable())
            test.eq(steps.call(h, "count", {}).total, 0)

            local _, conflict = instantiate(h, template, key, { title = "Different request" })
            code(conflict, "idempotency_conflict")
            local created, retry_err = instantiate(h, template, key)
            assert(created, steps.detail(retry_err))
            test.is_true(created.applied)
            test.is_nil(created.replayed)
            local replay = assert(instantiate(h, template, key))
            test.is_true(replay.replayed)
            test.eq(replay.outcomes[1].item, created.outcomes[1].item)
            test.eq(steps.call(h, "count", {}).total, 1)
        end)

        test.it("replays a committed Work apply after a transient response failure", function()
            local session = scoped.admin()
            local h = scoped.board(session)
            local attachment = activate(h)
            local template = publish(h, "Committed preset")
            local key = "committed-apply"
            local failed, err = fail_apply(session, "app:fail_template_instantiate", { after_commit = true, value = {
                board_id = h.id, template_id = "weekly", version = template.version, key = key } })
            test.is_nil(failed)
            code(err, "work_apply_unavailable")
            test.is_true(assert(err):retryable())
            test.eq(steps.call(h, "count", {}).total, 1)

            assert(h.call("apply_schema", { declaration = { plugins = {} } }))
            steps.detached(h, attachment)
            local replay, retry_err = instantiate(h, template, key)
            assert(replay, steps.detail(retry_err))
            test.is_true(replay.replayed)
            test.eq(steps.call(h, "count", {}).total, 1)
        end)

        test.it("creates one item when Automation retries a transient Work apply failure", function()
            local session = scoped.admin()
            local h = scoped.board(session)
            activate(h)
            local template = publish(h, "Recurring preset")
            local occurrence = uuid.v4()
            local failed = deliver(h, template, occurrence, 0, function(_, request)
                return fail_apply(session, "app:fail_template_action", request)
            end)
            test.is_false(failed.success)
            test.eq(failed.error.code, "work_apply_unavailable")
            test.is_true(failed.error.retriable)
            test.eq(steps.call(h, "count", {}).total, 0)

            local created = deliver(h, template, occurrence, 1)
            test.is_true(created.success, created.error and created.error.code)
            test.eq(created.result, "created")
            local replay = deliver(h, template, occurrence, 2)
            test.is_true(replay.success)
            test.eq(replay.result, "updated")
            test.eq(replay.dest_ref.id, created.dest_ref.id)
            test.eq(steps.call(h, "count", {}).total, 1)
        end)
    end)
end) }
