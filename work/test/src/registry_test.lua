-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- The prefix registry: a system component whose thread holds the claims, writable by
-- work administrators only, appended atomically with a board write.
local test = require("test")
local component = require("component")
local fixture = require("fixture")
local scoped = require("scoped")
local probe = require("probe")
local steps = require("steps")

local function registry_id(): string
    return assert(component.singleton_component_id("system", "work_registry")) :: string
end

local function claim_event(prefix: string, board: string): { [string]: unknown }
    return { type = "kickside.work.events:prefix.claimed", subject = "prefix:" .. prefix,
        body = { prefix = prefix, board = board, actor = "probe", at = "2026-11-03T00:00:00.000Z" } }
end

local function define()
    test.describe("prefix registry", function()
        test.it("claims a prefix through schema apply for a work administrator", function()
            local h = fixture.board({ bare = true })
            local prefix = fixture.fresh_prefix()
            local out, err = h.call("apply_schema", { declaration = fixture.declaration(prefix) })
            test.is_nil(err, steps.detail(err))
            test.eq(out.generation, 2)
        end)

        test.it("refuses claims from a member outside the administrator group", function()
            local h = fixture.board({ bare = true })
            local call = scoped.member().call
            local prefix = fixture.fresh_prefix()
            local out, err = call("append", { thread_id = registry_id(),
                events = { claim_event(prefix, h.id) }, expect = { subject = "prefix:" .. prefix, version = 0 } })
            test.is_nil(out)
            test.not_nil(err)
            test.eq((err :: error):kind(), errors.PERMISSION_DENIED, steps.detail(err))
        end)

        test.it("distinguishes board schema ADMIN from authority to claim a prefix", function()
            local owner, member = scoped.admin(), scoped.member()
            local h = scoped.board(owner)
            assert(h.call("grant", { subject_id = member.id, mask = 8 }))
            local applied = assert(member.call("apply_schema", { declaration = { key_prefix = h.prefix,
                fields = { { code = "memo", form = "text" } },
            } }, h.id))
            test.eq(applied.generation, 2)
            local _, denied = member.call("apply_schema", { declaration = { key_prefix = fixture.fresh_prefix() } }, h.id)
            test.not_nil(denied)
            test.eq(denied:kind(), errors.PERMISSION_DENIED)
            local current = assert(h.call("get_schema", {}))
            test.eq(current.generation, 2)
            test.eq(current.compiled.key_prefix, h.prefix)
        end)

        test.it("rolls back a prefix claim when a competing schema wins", function()
            local first = fixture.board()
            local prefix = fixture.fresh_prefix()
            probe.arm(first.id, { method = "apply_schema", request = {
                declaration = { fields = { { code = "competing", form = "text" } } },
            } })
            local _, err = first.call("apply_schema", {
                expected_generation = 1, declaration = { key_prefix = prefix },
            })
            test.eq(assert(err):kind(), errors.CONFLICT)
            test.eq(assert(first.call("get_schema", {})).compiled.key_prefix, first.prefix)
            local second = fixture.board({ declaration = fixture.declaration(prefix) })
            test.eq(assert(second.call("get_schema", {})).compiled.key_prefix, prefix)
        end)
    end)
end

return { run = test.run_cases(define) }
