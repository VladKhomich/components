-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local catalog = require("catalog")
local board = require("board")
local test = require("test")

local function check_failure(value: unknown, err: error?, expected: string)
    test.is_nil(value)
    local failure = assert(err)
    test.eq(failure:kind(), errors.INTERNAL)
    test.eq(failure:details().code, expected)
end

return { run = test.run_cases(function()
    test.describe("Work Templates catalog errors", function()
        local input = { board_id = "board", template_id = "weekly", version = "version", key = "key" }

        test.it("returns a native error when preset encoding returns no value", function()
            board.missing_client = false
            local value, err = catalog.publish({ board_id = input.board_id, template_id = input.template_id,
                title = "Weekly", preset = { op = "create", type = "task" } })
            check_failure(value, err, "template_preset_encoding_failed")
        end)

        test.it("returns a native error when the Work client is missing", function()
            board.missing_client = true
            local value, err = catalog.instantiate(input, "request")
            check_failure(value, err, "template_work_open_failed")
        end)

        test.it("returns a native error when request key hashing returns no value", function()
            board.missing_client = false
            local value, err = catalog.instantiate(input, "request")
            check_failure(value, err, "template_request_key_failed")
        end)
    end)
end) }
