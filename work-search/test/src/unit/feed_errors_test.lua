-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local feed = require("feed")
local fixture = require("fixture")

local function run_page()
    return feed.run({ thread_id = "board", range = { from_seq = 1, to_seq = 2 }, projection = {
        id = "projection", kind = "kickside.work.search:items", body = { worker_config = {
            plugin = "kickside.work.search:plugin", board_id = "board", attachment_id = "attachment", start_seq = 1,
        } },
    } })
end

return { run = test.run_cases(function()
    test.describe("Search feed attachment state", function()
        for _, case in ipairs({ { name = "missing" }, { name = "deleting", state = { deleting = true, revision = 2 } } }) do
            test.it("refuses a " .. case.name .. " attachment before reading the feed", function()
                fixture.reset(case.state, case.state)
                local result, err = run_page()
                test.is_nil(result)
                test.eq(fixture.feed_calls, 0)
                local failure = assert(err)
                test.eq(failure:kind(), errors.NOT_FOUND)
                test.is_false(failure:retryable())
                test.eq(failure:details().code, "search_attachment_unavailable")
            end)

            test.it("refuses an attachment that becomes " .. case.name .. " during the feed read", function()
                fixture.reset({ revision = 1 }, case.state)
                local result, err = run_page()
                test.is_nil(result)
                test.eq(fixture.feed_calls, 1)
                local failure = assert(err)
                test.eq(failure:kind(), errors.NOT_FOUND)
                test.is_false(failure:retryable())
                test.eq(failure:details().code, "search_attachment_unavailable")
            end)
        end

        test.it("returns a retryable error when a live attachment revision changes", function()
            fixture.reset({ revision = 1 }, { revision = 2 })
            local result, err = run_page()
            test.is_nil(result)
            test.eq(fixture.feed_calls, 1)
            local failure = assert(err)
            test.eq(failure:kind(), errors.UNAVAILABLE)
            test.is_true(failure:retryable())
            test.eq(failure:details().code, "search_projection_changed")
        end)
    end)
end) }
