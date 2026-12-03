-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local test = require("test")
local storage = require("storage")
local sql = require("sql")

return { run = test.run_cases(function()
    test.describe("Work Search transactions", function()
        test.it("returns a dialect lookup error before opening a transaction", function()
            local unavailable = errors.new({ kind = errors.UNAVAILABLE, message = "Database dialect unavailable" })
            local began, released = 0, 0
            local open = storage.open
            storage.open = function()
                return ({
                    type = function() return nil, unavailable end,
                    begin = function() began = began + 1 end,
                    release = function() released = released + 1 end,
                } :: any) :: sql.DB, nil
            end
            local function unexpected(_: storage.Transaction, _: boolean): (boolean?, error?)
                return true, nil
            end
            local written, write_err = storage.with_tx(unexpected)
            local read, read_err = storage.with_snapshot(unexpected)
            storage.open = open

            test.is_nil(written)
            test.is_nil(read)
            test.eq(write_err, unavailable)
            test.eq(read_err, unavailable)
            test.eq(began, 0)
            test.eq(released, 2)
        end)
    end)
end) }
