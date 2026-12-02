-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")
local json = require("json")
local logger = require("logger")

local function measure(h: fixture.Handle, name: string, escaped: integer)
    local largest = 0
    for _, event in ipairs(steps.events(h)) do
        if event.type == "kickside.work.events:" .. name then
            largest = math.max(largest, #assert(json.encode(event.body)))
        end
    end
    test.is_true(largest >= escaped)
    logger:info("Work boundary event", { event = name, bytes = largest })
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
            local added = steps.one(h, { op = "comment", item = item, body = body })
            test.eq(added.status, "applied")
            local replacement = string.rep("\2", #body)
            test.eq(steps.one(h, { op = "comment", item = item, comment = added.comment, body = replacement }).status, "applied")
            measure(h, "comment.added", #body * 6)
            measure(h, "comment.edited", #body * 6)
            refused(h, { op = "comment", item = item, body = body .. "\1" })
            refused(h, { op = "comment", item = item, comment = added.comment, body = replacement .. "\1" })
        end)
        test.it("appends item text at the bound and refuses one byte over", function()
            local h = fixture.board()
            local body = string.rep("\1", 128 * 1024)
            local item = steps.create(h, "task", { title = body })
            local replacement = string.rep("\2", #body)
            test.eq(steps.one(h, { op = "set", item = item, values = { title = replacement } }).status, "applied")
            measure(h, "item.created", #body * 6)
            measure(h, "item.changed", #body * 12)
            refused(h, { op = "set", item = item, values = { title = replacement .. "\1" } })
        end)
        test.it("appends schema text at the bound and refuses one byte over", function()
            local h = fixture.board()
            local d = fixture.declaration(h.prefix)
            local title = string.rep("\1", 128 * 1024)
            d.processes[1].name = title
            assert(h.call("apply_schema", { declaration = d }))
            measure(h, "schema.applied", #title * 12)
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
