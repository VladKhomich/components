-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local component = require("component")
local fixture = require("fixture")
local scoped = require("scoped")
local steps = require("steps")

local function define()
    test.describe("prefix release authority", function()
        test.it("denies a work administrator appending a prefix release directly", function()
            local admin = scoped.admin()
            local h = scoped.board(admin)
            local id = assert(component.singleton_component_id("system", "work_registry"))
            local out, err = admin.call("append", { thread_id = id, events = {
                { type = "kickside.work.events:prefix.released", subject = "prefix:" .. h.prefix,
                  body = { prefix = h.prefix, board = h.id, at = "2026-11-04T00:00:00.000Z" } },
            } }, h.id)
            test.is_nil(out)
            test.not_nil(err)
            test.eq((err :: error):kind(), errors.PERMISSION_DENIED, steps.detail(err))
            local other = scoped.board(admin)
            local _, taken = other.call("apply_schema", { declaration = fixture.declaration(h.prefix) })
            test.eq(assert(taken):details().code, "key_prefix_taken")
        end)
    end)
end

return { run = test.run_cases(define) }
