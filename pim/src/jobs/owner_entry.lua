-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local database = require("database")
local defaults = require("defaults")
local owner = require("owner")
local time = require("time")

local function run(_input: unknown): owner.Result
    local base, err = defaults.read()
    if err or not base then return { success = false, error = err } end
    local result, db_err = database.with_db(function(db)
        return owner.sweep(db, base, time.now():unix()), nil
    end)
    return result or { success = false, error = db_err }
end

return { run = run }
