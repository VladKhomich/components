-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board = require("board")
local fixture = require("fixture")
local scoped = require("scoped")
local security = require("security")
local steps = require("steps")
local test = require("test")

local function prepare(request)
    assert(security.actor():id() == request.input.actor)
    assert(request.attachment_id and request.generation > 0 and request.transition == "finish")
    local handle, open_err = board.board()
    if not handle then return nil, open_err end
    local result, err = handle:get({ board_id = request.board_id,
        item = { id = request.input.target }, min_seq = request.as_of })
    if not result then return nil, err end
    local page, query_err = handle:query({ board_id = request.board_id, min_seq = request.as_of,
        where = { field = "id", op = "eq", value = request.input.target } })
    if not page then return nil, query_err end
    assert(#page.items == 1 and page.as_of == request.as_of and result.as_of == request.as_of)
    if request.input.refuse then
        return nil, errors.new({ kind = errors.INVALID, message = "Preparation refused.", details = { code = "fixture_refused" } })
    end
    return { ops = { { op = "set", item = result.item.id, expect_version = result.item.version, values = { title = "Prepared" } } } }, nil
end

local function define()
    test.describe("transition preparation", function()
        test.it("prepares outside the apply snapshot under the caller and commits one batch", function()
            local owner, member = scoped.admin(), scoped.member()
            local h = scoped.board(owner, {
                key_prefix = fixture.fresh_prefix(),
                fields = { { code = "title", form = "text" }, { code = "level", form = "text", index = "key" } },
                item_types = { { id = "task", process = "flow", fields = { "title", "level" } } },
                processes = { { id = "flow", initial = "open",
                    states = { { id = "open", category = "started" }, { id = "done", category = "completed" } },
                    transitions = { { id = "finish", from = { "open" }, to = "done", preparer = "app.review_plugin:finish" } } } },
                plugins = { { use = "app.review_plugin:competing_plugin" } },
                visibility = { field = "level", bypass = "admin",
                    levels = { { id = "private", holders = { { user = owner.id } } } } },
            })
            steps.wait_for("preparer attachment ready", function()
                return steps.call(h, "plugin_context", { plugin = "app.review_plugin:competing_plugin" }).lifecycle.state == "ready"
            end)
            assert(h.call("grant", { subject_id = member.id, mask = 3 }))
            local source = steps.create(h, "task")
            local public = steps.create(h, "task", { title = "Public" })
            local hidden = steps.create(h, "task", { title = "Hidden", level = "private" })
            local before = assert(steps.get(h, source))
            local op = { op = "transition", transition = "finish", item = source, expect_version = before.item.version }
            local function apply(target: string, refuse: boolean?)
                op.input = { actor = member.id, target = target, refuse = refuse }
                return member.call("apply", { expected_head = before.as_of, key = "prepare-finish", ops = { op } }, h.id)
            end
            local value, err = apply(hidden)
            test.is_nil(value)
            test.eq(assert(err):kind(), errors.NOT_FOUND)
            local refused, refusal = apply(public, true)
            test.is_nil(refused)
            test.eq(assert(refusal):details().code, "fixture_refused")
            test.eq(assert(steps.get(h, source)).as_of, before.as_of)
            test.eq(assert(steps.get(h, source)).item.state, "open")
            test.eq(assert(steps.get(h, public)).item.values.title, "Public")
            op.input = nil
            local bypass = assert(member.call("apply", { ops = { op } }, h.id))
            test.is_false(bypass.applied)
            local committed, commit_err = apply(public)
            assert(committed, tostring(commit_err))
            test.is_true(committed.applied)
            test.eq(#committed.outcomes, 2)
            test.eq(assert(steps.get(h, source)).item.state, "done")
            test.eq(assert(steps.get(h, public)).item.values.title, "Prepared")
            test.eq(assert(steps.get(h, hidden)).item.values.title, "Hidden")
            local replay = assert(apply(public))
            test.is_true(replay.replayed)
            test.eq(replay.seq, committed.seq)
        end)
    end)
end

return { run = test.run_cases(define), prepare = prepare }
