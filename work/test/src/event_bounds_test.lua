-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local json = require("json")

local function measured(h: fixture.Handle, name: string): integer
    local largest = 0
    for _, event in ipairs(steps.events(h)) do
        if event.type == "kickside.work.events:" .. name then
            largest = math.max(largest, #assert(json.encode(event.body)))
        end
    end
    return largest
end

local function refused(h: fixture.Handle, op: steps.Map)
    local before = #steps.events(h)
    local _, err = steps.apply(h, { op }, { key = "over-limit" })
    test.not_nil(err)
    test.eq(assert(err):kind(), errors.INVALID)
    test.eq(assert(err):details().code, "event_too_large")
    test.eq(#steps.events(h), before)
end

local function define()
    test.describe("Work event bounds", function()
        test.it("appends comment text at the bound and refuses one byte over", function()
            local h = fixture.board()
            local item = steps.create(h, "task")
            local body = string.rep("\1", 64 * 1024)
            test.eq(steps.one(h, { op = "comment", item = item, body = body }).status, "applied")
            print("comment.added encoded bytes", measured(h, "comment.added"))
            refused(h, { op = "comment", item = item, body = body .. "\1" })
        end)
        test.it("appends item text at the bound and refuses one byte over", function()
            local h = fixture.board()
            local body = string.rep("\1", 128 * 1024)
            local item = steps.create(h, "task", { title = body })
            local replacement = string.rep("\2", #body)
            test.eq(steps.one(h, { op = "set", item = item, values = { title = replacement } }).status, "applied")
            print("item.created encoded bytes", measured(h, "item.created"))
            print("item.changed encoded bytes", measured(h, "item.changed"))
            refused(h, { op = "set", item = item, values = { title = replacement .. "\1" } })
        end)
        test.it("appends schema text at the bound and refuses one byte over", function()
            local h = fixture.board()
            local d = fixture.declaration(h.prefix)
            local title = string.rep("\1", 128 * 1024)
            d.processes[1].name = title
            assert(h.call("apply_schema", { declaration = d }))
            print("schema.applied encoded bytes", measured(h, "schema.applied"))
            local before = #steps.events(h)
            d.processes[1].name = title .. "\1"
            local _, err = h.call("apply_schema", { declaration = d, key = "over-limit" })
            test.not_nil(err)
            test.eq(assert(err):kind(), errors.INVALID)
            test.eq(assert(err):details().code, "event_too_large")
            test.eq(#steps.events(h), before)
        end)
    end)
end
return { run = test.run_cases(define) }
