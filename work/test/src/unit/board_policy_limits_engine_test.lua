-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local test = require("test")
local steps = require("steps")
local fixture = require("fixture")
local database = require("database")
local scoped = require("scoped")
local retention = require("retention")
local links = require("links")
local budget = require("budget")
local job_deadline = require("job_deadline")
local clock = require("clock")
local policy = require("policy")
local function define()
    test.describe("retention, board policy and operation limits", function()
        local hold_settings, reset_settings = steps.held_settings({"command_deadline_ms","read_deadline_ms"})
        test.after_each(reset_settings)
        test.it("returns an unavailable error when the comment setting is missing", function()
            local effective, err = policy.effective({ audit = "fields", audit_days = 365, trash_days = 14,
                tombstone_days = 365, interval_days = 365 }, nil)
            test.is_nil(effective)
            test.eq(assert(err):kind(), errors.UNAVAILABLE)
            test.eq(err:details().code, "contract_unavailable")
            test.eq(err:message(), "setting kickside.work.comments_per_item is unavailable")
        end)
        test.it("uses the declared finite windows when board policy sets zero", function()
            local h = fixture.board()
            steps.call(h, "apply_schema", { declaration = { policy = { audit_days = 0, interval_days = 0 } } })
            local effective = steps.call(h, "get_schema", {}).compiled.policy
            test.eq(effective.audit_days, 365)
            test.eq(effective.interval_days, 365)
            local item = steps.create(h, "task")
            test.eq(steps.one(h, { op = "delete", item = item }).status, "applied")
            steps.purge(h, item)
        end)
        test.it("deletes incoming links in bounded complete-key pages without touching surviving targets", function()
            local admin = scoped.admin()
            local target, a, b = scoped.board(admin), scoped.board(admin), scoped.board(admin)
            local id = steps.create(target, "task")
            local survivor = steps.create(a, "task")
            local preserved = steps.create(b, "task")
            test.eq(steps.one(b, { op = "link", item = preserved, type = "relates",
                target = { board = a.id, item = survivor } }).status, "applied")
            for _, source in ipairs({ a, b }) do
                for first = 1, 205, 50 do
                    local creates: { steps.Map } = {}
                    for _ = first, math.min(first + 49, 205) do creates[#creates + 1] = { op = "create", type = "task" } end
                    local applied = assert(steps.apply(source, creates))
                    local batch: { steps.Map } = {}
                    for _, outcome in ipairs(applied.outcomes :: { steps.Map }) do
                        test.eq(outcome.status, "applied")
                        batch[#batch + 1] = { op = "link", item = outcome.item, type = "relates", target = { board = target.id, item = id } }
                    end
                    local linked = assert(steps.apply(source, batch))
                    for _, outcome in ipairs(linked.outcomes :: { steps.Map }) do test.eq(outcome.status, "applied") end
                end
            end
            local db = assert(database.open())
            local tx = assert(db:begin())
            for _ = 1, 4 do
                local page = assert(retention.delete_board(tx, db:type(), target.id, 100))
                test.eq(page.deleted, 100)
                test.is_true(page.needs_continue)
            end
            test.is_true(assert(links.exists(tx, b.id, preserved, "relates", a.id, survivor)))
            assert(tx:rollback())
            db:release()
            local deletion = steps.call(target, "delete", {})
            steps.deleted(target.id, nil, deletion.job_id :: string)
            local remaining = steps.call(b, "list_links", { item = { id = preserved } })
            test.eq(#remaining.links, 1)
        end)
        test.it("raises command and read deadlines through validated settings", function()
            local h=fixture.board()
            hold_settings(h)
            for _,key in ipairs({"command_deadline_ms","read_deadline_ms"}) do
                assert(h.call("set_setting",{namespace="kickside.work",key=key,value=10000}).success)
            end
            local before=clock.deadline(0, time.now()).ns
            local command=assert(job_deadline.bound(nil))
            local read=assert(budget.start(nil))
            for _,key in ipairs({"command_deadline_ms","read_deadline_ms"}) do assert(h.call("unset_setting",{namespace="kickside.work",key=key})) end
            test.is_true(command.ns-before>8000000000)
            test.is_true(read.deadline.ns-before>8000000000)
            local caller=clock.deadline(10, time.now())
            local short=assert(budget.start({deadline=caller.at}))
            test.eq(short.deadline.ns,caller.ns)
        end)
    end)
end
return {run=test.run_cases(define)}
