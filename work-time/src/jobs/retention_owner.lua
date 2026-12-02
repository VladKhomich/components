-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local time = require("time")
local storage = require("storage")
local retention = require("retention")

local function run(): retention.Result
    local deleted = 0
    local now = time.now()
    local result, err = storage.with_db(function(db)
        local outcome = retention.sweep(db, now)
        deleted = outcome.deleted
        return outcome, outcome.error
    end)
    return result or { success = false, deleted = deleted, error = err }
end

return { run = run }
