-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local fixture = require("fixture")
local scoped = require("scoped")
local database = require("database")
local retention = require("retention")
local time = require("time")
local history = require("history")
local values = require("values")

local function define()
    test.describe("durable catalog reads", function()
        test.it("keeps releases, publications and products readable after audit history expires", function()
            local h = scoped.catalog(scoped.member())
            fixture.boot(h)
            local outcome = assert(h.call("release", { items = { { product = { sku = "RDG-moss-40" }, expect_version = 1, channels = { "web" } } } })).outcomes[1]
            test.eq(outcome.outcome, "released")
            local methods = {
                { method = "get_release", request = { release_id = outcome.release_id } },
                { method = "list_publications", request = { channel = "web" } },
                { method = "list_changes", request = { limit = 500 } },
                { method = "get", request = { product = { sku = "RDG-moss-40" } } },
            }
            local before: { string } = {}
            for i, probe in ipairs(methods) do before[i] = values.canonical(assert(h.call(probe.method, probe.request))) end
            test.is_true(assert(h.call("settle", {})).done)
            local existing = assert(h.call("list_history", { limit = 200 })).entries
            test.is_true(#existing > 0)
            local removed = assert(database.with_tx("expire audit history", function(tx)
                return history.prune(tx, h.id, retention.at(time.now():unix() + retention.DAY), 200)
            end))
            test.eq(removed, #existing)
            test.eq(#assert(h.call("list_history", { limit = 200 })).entries, 0)
            for i, probe in ipairs(methods) do
                local out, err = h.call(probe.method, probe.request)
                test.is_nil(err, tostring(err))
                test.eq(values.canonical(out), before[i], probe.method)
            end
        end)
    end)
end
return { run = test.run_cases(define) }
